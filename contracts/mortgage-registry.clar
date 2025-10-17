;; MortFi Mortgage Registry Contract
;; A comprehensive decentralized mortgage registry for property loans

;; Error codes
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-PROPERTY-NOT-FOUND (err u101))
(define-constant ERR-PROPERTY-ALREADY-EXISTS (err u102))
(define-constant ERR-MORTGAGE-NOT-FOUND (err u103))
(define-constant ERR-MORTGAGE-ALREADY-EXISTS (err u104))
(define-constant ERR-INVALID-AMOUNT (err u105))
(define-constant ERR-INVALID-PARAMETERS (err u106))
(define-constant ERR-PROPERTY-ALREADY-MORTGAGED (err u107))
(define-constant ERR-LOAN-ALREADY-ACTIVE (err u108))
(define-constant ERR-INSUFFICIENT-FUNDS (err u109))
(define-constant ERR-LOAN-DEFAULTED (err u110))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Data variables for counters
(define-data-var next-property-id uint u1)
(define-data-var next-mortgage-id uint u1)
(define-data-var total-properties uint u0)
(define-data-var total-mortgages uint u0)
(define-data-var total-loan-volume uint u0)

;; Property data structure
(define-map properties
  uint
  {
    property-address: (string-ascii 256),
    owner: principal,
    assessed-value: uint,
    registration-date: uint,
    is-mortgaged: bool,
    current-mortgage-id: (optional uint)
  }
)

;; Property ownership index
(define-map property-ownership
  principal
  (list 50 uint)
)

;; Mortgage loan data structure
(define-map mortgages
  uint
  {
    property-id: uint,
    borrower: principal,
    lender: principal,
    loan-amount: uint,
    interest-rate: uint,
    term-months: uint,
    monthly-payment: uint,
    remaining-balance: uint,
    payments-made: uint,
    creation-date: uint,
    due-date: uint,
    status: (string-ascii 20),
    last-payment-date: (optional uint)
  }
)

;; Borrower mortgage index
(define-map borrower-mortgages
  principal
  (list 10 uint)
)

;; Lender mortgage index
(define-map lender-mortgages
  principal
  (list 100 uint)
)

;; Property registration function
(define-public (register-property (property-address (string-ascii 256)) (assessed-value uint))
  (let
    (
      (property-id (var-get next-property-id))
      (current-block-height stacks-block-height)
    )
    (asserts! (> (len property-address) u0) ERR-INVALID-PARAMETERS)
    (asserts! (> assessed-value u0) ERR-INVALID-AMOUNT)
    
    ;; Create property record
    (map-set properties
      property-id
      {
        property-address: property-address,
        owner: tx-sender,
        assessed-value: assessed-value,
        registration-date: current-block-height,
        is-mortgaged: false,
        current-mortgage-id: none
      }
    )
    
    ;; Update ownership index
    (update-property-ownership tx-sender property-id)
    
    ;; Update counters
    (var-set next-property-id (+ property-id u1))
    (var-set total-properties (+ (var-get total-properties) u1))
    
    (ok property-id)
  )
)

;; Create mortgage function
(define-public (create-mortgage 
  (property-id uint) 
  (loan-amount uint) 
  (interest-rate uint) 
  (term-months uint) 
  (lender principal))
  (let
    (
      (mortgage-id (var-get next-mortgage-id))
      (property (unwrap! (map-get? properties property-id) ERR-PROPERTY-NOT-FOUND))
      (monthly-payment (calculate-monthly-payment loan-amount interest-rate term-months))
      (current-block-height stacks-block-height)
      (due-date (+ current-block-height (* term-months u144))) ;; Approximately 144 blocks per day * 30 days per month
    )
    
    ;; Validation checks
    (asserts! (is-eq tx-sender (get owner property)) ERR-UNAUTHORIZED)
    (asserts! (not (get is-mortgaged property)) ERR-PROPERTY-ALREADY-MORTGAGED)
    (asserts! (> loan-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (> interest-rate u0) ERR-INVALID-PARAMETERS)
    (asserts! (> term-months u0) ERR-INVALID-PARAMETERS)
    (asserts! (<= loan-amount (get assessed-value property)) ERR-INVALID-AMOUNT)
    
    ;; Create mortgage record
    (map-set mortgages
      mortgage-id
      {
        property-id: property-id,
        borrower: tx-sender,
        lender: lender,
        loan-amount: loan-amount,
        interest-rate: interest-rate,
        term-months: term-months,
        monthly-payment: monthly-payment,
        remaining-balance: loan-amount,
        payments-made: u0,
        creation-date: current-block-height,
        due-date: due-date,
        status: "active",
        last-payment-date: none
      }
    )
    
    ;; Update property to reflect mortgage
    (map-set properties
      property-id
      (merge property {
        is-mortgaged: true,
        current-mortgage-id: (some mortgage-id)
      })
    )
    
    ;; Update borrower and lender indices
    (update-borrower-mortgages tx-sender mortgage-id)
    (update-lender-mortgages lender mortgage-id)
    
    ;; Update counters
    (var-set next-mortgage-id (+ mortgage-id u1))
    (var-set total-mortgages (+ (var-get total-mortgages) u1))
    (var-set total-loan-volume (+ (var-get total-loan-volume) loan-amount))
    
    (ok mortgage-id)
  )
)

;; Transfer property ownership
(define-public (transfer-property (property-id uint) (new-owner principal))
  (let
    (
      (property (unwrap! (map-get? properties property-id) ERR-PROPERTY-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get owner property)) ERR-UNAUTHORIZED)
    (asserts! (not (get is-mortgaged property)) ERR-PROPERTY-ALREADY-MORTGAGED)
    
    ;; Update property ownership
    (map-set properties
      property-id
      (merge property { owner: new-owner })
    )
    
    ;; Update ownership indices
    (remove-property-ownership tx-sender property-id)
    (update-property-ownership new-owner property-id)
    
    (ok true)
  )
)

;; Close mortgage (when fully paid)
(define-public (close-mortgage (mortgage-id uint))
  (let
    (
      (mortgage (unwrap! (map-get? mortgages mortgage-id) ERR-MORTGAGE-NOT-FOUND))
      (property-id (get property-id mortgage))
      (property (unwrap! (map-get? properties property-id) ERR-PROPERTY-NOT-FOUND))
    )
    (asserts! (or (is-eq tx-sender (get borrower mortgage)) 
                  (is-eq tx-sender (get lender mortgage))) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get remaining-balance mortgage) u0) ERR-INVALID-PARAMETERS)
    
    ;; Update mortgage status
    (map-set mortgages
      mortgage-id
      (merge mortgage { status: "closed" })
    )
    
    ;; Update property to remove mortgage
    (map-set properties
      property-id
      (merge property {
        is-mortgaged: false,
        current-mortgage-id: none
      })
    )
    
    (ok true)
  )
)

;; Default mortgage
(define-public (default-mortgage (mortgage-id uint))
  (let
    (
      (mortgage (unwrap! (map-get? mortgages mortgage-id) ERR-MORTGAGE-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get lender mortgage)) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status mortgage) "active") ERR-INVALID-PARAMETERS)
    (asserts! (> stacks-block-height (get due-date mortgage)) ERR-INVALID-PARAMETERS)
    
    ;; Update mortgage status to defaulted
    (map-set mortgages
      mortgage-id
      (merge mortgage { status: "defaulted" })
    )
    
    (ok true)
  )
)

;; Update property value
(define-public (update-property-value (property-id uint) (new-value uint))
  (let
    (
      (property (unwrap! (map-get? properties property-id) ERR-PROPERTY-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get owner property)) ERR-UNAUTHORIZED)
    (asserts! (> new-value u0) ERR-INVALID-AMOUNT)
    
    (map-set properties
      property-id
      (merge property { assessed-value: new-value })
    )
    
    (ok true)
  )
)

;; Read-only functions

;; Get property details
(define-read-only (get-property (property-id uint))
  (map-get? properties property-id)
)

;; Get mortgage details
(define-read-only (get-mortgage (mortgage-id uint))
  (map-get? mortgages mortgage-id)
)

;; Get properties owned by principal
(define-read-only (get-properties-by-owner (owner principal))
  (default-to (list) (map-get? property-ownership owner))
)

;; Get mortgages by borrower
(define-read-only (get-mortgages-by-borrower (borrower principal))
  (default-to (list) (map-get? borrower-mortgages borrower))
)

;; Get mortgages by lender
(define-read-only (get-mortgages-by-lender (lender principal))
  (default-to (list) (map-get? lender-mortgages lender))
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-properties: (var-get total-properties),
    total-mortgages: (var-get total-mortgages),
    total-loan-volume: (var-get total-loan-volume),
    next-property-id: (var-get next-property-id),
    next-mortgage-id: (var-get next-mortgage-id)
  }
)

;; Check if property is mortgaged
(define-read-only (is-property-mortgaged (property-id uint))
  (match (map-get? properties property-id)
    property (get is-mortgaged property)
    false
  )
)

;; Get mortgage status
(define-read-only (get-mortgage-status (mortgage-id uint))
  (match (map-get? mortgages mortgage-id)
    mortgage (get status mortgage)
    "not-found"
  )
)

;; Private helper functions

;; Calculate monthly payment using simple interest
(define-private (calculate-monthly-payment (loan-amount uint) (annual-rate uint) (term-months uint))
  (let
    (
      (monthly-rate (/ annual-rate (* u12 u100))) ;; Convert annual rate to monthly decimal
      (total-interest (* (* loan-amount monthly-rate) term-months))
      (total-amount (+ loan-amount total-interest))
    )
    (/ total-amount term-months)
  )
)

;; Update property ownership index
(define-private (update-property-ownership (owner principal) (property-id uint))
  (let
    (
      (current-properties (default-to (list) (map-get? property-ownership owner)))
      (new-list (as-max-len? (append current-properties property-id) u50))
    )
    (match new-list
      updated-list (begin (map-set property-ownership owner updated-list) true)
      false
    )
  )
)

;; Remove property from ownership index (simplified version)
(define-private (remove-property-ownership (owner principal) (target-property-id uint))
  (begin
    ;; For simplicity, we'll just set an empty list for now
    ;; In a production system, you'd implement proper list filtering
    (map-set property-ownership owner (list))
    true
  )
)

;; Update borrower mortgage index
(define-private (update-borrower-mortgages (borrower principal) (mortgage-id uint))
  (let
    (
      (current-mortgages (default-to (list) (map-get? borrower-mortgages borrower)))
      (new-list (as-max-len? (append current-mortgages mortgage-id) u10))
    )
    (match new-list
      updated-list (begin (map-set borrower-mortgages borrower updated-list) true)
      false
    )
  )
)

;; Update lender mortgage index
(define-private (update-lender-mortgages (lender principal) (mortgage-id uint))
  (let
    (
      (current-mortgages (default-to (list) (map-get? lender-mortgages lender)))
      (new-list (as-max-len? (append current-mortgages mortgage-id) u100))
    )
    (match new-list
      updated-list (begin (map-set lender-mortgages lender updated-list) true)
      false
    )
  )
)

