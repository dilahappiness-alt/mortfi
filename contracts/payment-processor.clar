;; MortFi Payment Processor Contract
;; Handles mortgage payment processing, interest calculations, and payment tracking

;; Error codes
(define-constant ERR-UNAUTHORIZED (err u200))
(define-constant ERR-PAYMENT-NOT-FOUND (err u201))
(define-constant ERR-INSUFFICIENT-PAYMENT (err u202))
(define-constant ERR-INVALID-AMOUNT (err u203))
(define-constant ERR-PAYMENT-ALREADY-EXISTS (err u204))
(define-constant ERR-MORTGAGE-NOT-ACTIVE (err u205))
(define-constant ERR-PAYMENT-OVERDUE (err u206))
(define-constant ERR-INVALID-PARAMETERS (err u207))
(define-constant ERR-PAYMENT-SCHEDULE-ERROR (err u208))
(define-constant ERR-INTEREST-CALCULATION-ERROR (err u209))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant BLOCKS-PER-DAY u144) ;; Approximate blocks per day on Stacks
(define-constant DAYS-PER-MONTH u30)
(define-constant LATE-FEE-RATE u5) ;; 5% late fee
(define-constant GRACE-PERIOD-DAYS u15) ;; 15 day grace period

;; Data variables for payment tracking
(define-data-var next-payment-id uint u1)
(define-data-var total-payments uint u0)
(define-data-var total-payment-volume uint u0)
(define-data-var total-interest-collected uint u0)
(define-data-var total-late-fees uint u0)

;; Payment record structure
(define-map payments
  uint
  {
    mortgage-id: uint,
    payer: principal,
    amount: uint,
    principal-amount: uint,
    interest-amount: uint,
    late-fee: uint,
    payment-date: uint,
    due-date: uint,
    is-late: bool,
    payment-method: (string-ascii 20),
    status: (string-ascii 20)
  }
)

;; Payment schedule tracking
(define-map payment-schedules
  uint ;; mortgage-id
  {
    monthly-payment: uint,
    next-due-date: uint,
    payments-remaining: uint,
    last-payment-date: (optional uint),
    total-paid: uint,
    interest-paid: uint,
    principal-paid: uint
  }
)

;; Mortgage payment history index
(define-map mortgage-payments
  uint ;; mortgage-id
  (list 360 uint) ;; payment-ids, max 30 years of payments
)

;; Borrower payment history
(define-map borrower-payment-history
  principal
  (list 1000 uint) ;; payment-ids
)

;; Late payment tracking
(define-map late-payments
  uint ;; mortgage-id
  {
    overdue-amount: uint,
    days-overdue: uint,
    late-fees-accrued: uint,
    last-calculated: uint
  }
)

;; Initialize payment schedule for a mortgage
(define-public (initialize-payment-schedule 
  (mortgage-id uint)
  (monthly-payment uint)
  (payment-count uint)
  (first-due-date uint))
  (begin
    (asserts! (> monthly-payment u0) ERR-INVALID-AMOUNT)
    (asserts! (> payment-count u0) ERR-INVALID-PARAMETERS)
    
    ;; Create payment schedule
    (map-set payment-schedules
      mortgage-id
      {
        monthly-payment: monthly-payment,
        next-due-date: first-due-date,
        payments-remaining: payment-count,
        last-payment-date: none,
        total-paid: u0,
        interest-paid: u0,
        principal-paid: u0
      }
    )
    
    ;; Initialize payment history for mortgage
    (map-set mortgage-payments mortgage-id (list))
    
    (ok true)
  )
)

;; Make a mortgage payment
(define-public (make-payment (mortgage-id uint) (payment-amount uint))
  (let
    (
      (payment-id (var-get next-payment-id))
      (schedule (unwrap! (map-get? payment-schedules mortgage-id) ERR-PAYMENT-NOT-FOUND))
      (current-block-height stacks-block-height)
      (is-payment-late (> current-block-height (get next-due-date schedule)))
      (late-fee (if is-payment-late (calculate-late-fee (get monthly-payment schedule)) u0))
      (required-payment (+ (get monthly-payment schedule) late-fee))
    )
    
    ;; Validation
    (asserts! (> payment-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= payment-amount required-payment) ERR-INSUFFICIENT-PAYMENT)
    (asserts! (> (get payments-remaining schedule) u0) ERR-MORTGAGE-NOT-ACTIVE)
    
    ;; Calculate payment breakdown
    (let
      (
        (interest-portion (calculate-interest-portion mortgage-id payment-amount))
        (principal-portion (- payment-amount interest-portion late-fee))
        (due-date (get next-due-date schedule))
      )
      
      ;; Create payment record
      (map-set payments
        payment-id
        {
          mortgage-id: mortgage-id,
          payer: tx-sender,
          amount: payment-amount,
          principal-amount: principal-portion,
          interest-amount: interest-portion,
          late-fee: late-fee,
          payment-date: current-block-height,
          due-date: due-date,
          is-late: is-payment-late,
          payment-method: "direct",
          status: "completed"
        }
      )
      
      ;; Update payment schedule
      (update-payment-schedule mortgage-id payment-amount interest-portion principal-portion)
      
      ;; Update payment history indices
      (update-mortgage-payment-history mortgage-id payment-id)
      (update-borrower-payment-history tx-sender payment-id)
      
      ;; Update contract statistics
      (var-set next-payment-id (+ payment-id u1))
      (var-set total-payments (+ (var-get total-payments) u1))
      (var-set total-payment-volume (+ (var-get total-payment-volume) payment-amount))
      (var-set total-interest-collected (+ (var-get total-interest-collected) interest-portion))
      (var-set total-late-fees (+ (var-get total-late-fees) late-fee))
      
      ;; Clear late payment tracking if payment was made
      (if is-payment-late
        (map-delete late-payments mortgage-id)
        true
      )
      
      (ok payment-id)
    )
  )
)

;; Process automatic payment (for future integration with payment services)
(define-public (process-automatic-payment 
  (mortgage-id uint)
  (payment-amount uint)
  (payment-source (string-ascii 50)))
  (let
    (
      (payment-id (var-get next-payment-id))
      (schedule (unwrap! (map-get? payment-schedules mortgage-id) ERR-PAYMENT-NOT-FOUND))
      (current-block-height stacks-block-height)
    )
    
    ;; Only allow authorized payment processors or contract owner to call this
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (> payment-amount u0) ERR-INVALID-AMOUNT)
    
    ;; Calculate payment breakdown
    (let
      (
        (interest-portion (calculate-interest-portion mortgage-id payment-amount))
        (principal-portion (- payment-amount interest-portion))
        (due-date (get next-due-date schedule))
      )
      
      ;; Create payment record
      (map-set payments
        payment-id
        {
          mortgage-id: mortgage-id,
          payer: tx-sender, ;; In real implementation, this would be the borrower
          amount: payment-amount,
          principal-amount: principal-portion,
          interest-amount: interest-portion,
          late-fee: u0,
          payment-date: current-block-height,
          due-date: due-date,
          is-late: false,
          payment-method: "automatic",
          status: "completed"
        }
      )
      
      ;; Update payment schedule and statistics
      (update-payment-schedule mortgage-id payment-amount interest-portion principal-portion)
      (update-mortgage-payment-history mortgage-id payment-id)
      
      (var-set next-payment-id (+ payment-id u1))
      (var-set total-payments (+ (var-get total-payments) u1))
      (var-set total-payment-volume (+ (var-get total-payment-volume) payment-amount))
      (var-set total-interest-collected (+ (var-get total-interest-collected) interest-portion))
      
      (ok payment-id)
    )
  )
)

;; Mark payment as failed
(define-public (mark-payment-failed (payment-id uint) (reason (string-ascii 100)))
  (let
    (
      (payment (unwrap! (map-get? payments payment-id) ERR-PAYMENT-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    
    ;; Update payment status
    (map-set payments
      payment-id
      (merge payment { status: "failed" })
    )
    
    (ok true)
  )
)

;; Calculate and update overdue payments
(define-public (update-overdue-status (mortgage-id uint))
  (let
    (
      (schedule (unwrap! (map-get? payment-schedules mortgage-id) ERR-PAYMENT-NOT-FOUND))
      (current-block-height stacks-block-height)
      (days-overdue (/ (- current-block-height (get next-due-date schedule)) BLOCKS-PER-DAY))
    )
    (asserts! (> current-block-height (get next-due-date schedule)) ERR-PAYMENT-OVERDUE)
    
    ;; Calculate overdue amounts and fees
    (let
      (
        (overdue-amount (get monthly-payment schedule))
        (late-fees (calculate-progressive-late-fee overdue-amount days-overdue))
      )
      
      ;; Update late payment tracking
      (map-set late-payments
        mortgage-id
        {
          overdue-amount: overdue-amount,
          days-overdue: days-overdue,
          late-fees-accrued: late-fees,
          last-calculated: current-block-height
        }
      )
      
      (ok true)
    )
  )
)

;; Read-only functions

;; Get payment details
(define-read-only (get-payment (payment-id uint))
  (map-get? payments payment-id)
)

;; Get payment schedule for mortgage
(define-read-only (get-payment-schedule (mortgage-id uint))
  (map-get? payment-schedules mortgage-id)
)

;; Get payment history for mortgage
(define-read-only (get-mortgage-payment-history (mortgage-id uint))
  (default-to (list) (map-get? mortgage-payments mortgage-id))
)

;; Get borrower payment history
(define-read-only (get-borrower-payment-history (borrower principal))
  (default-to (list) (map-get? borrower-payment-history borrower))
)

;; Get late payment information
(define-read-only (get-late-payment-info (mortgage-id uint))
  (map-get? late-payments mortgage-id)
)

;; Calculate next payment due date
(define-read-only (get-next-payment-due (mortgage-id uint))
  (match (map-get? payment-schedules mortgage-id)
    schedule (get next-due-date schedule)
    u0
  )
)

;; Check if payment is overdue
(define-read-only (is-payment-overdue (mortgage-id uint))
  (match (map-get? payment-schedules mortgage-id)
    schedule (> stacks-block-height (get next-due-date schedule))
    false
  )
)

;; Get contract payment statistics
(define-read-only (get-payment-stats)
  {
    total-payments: (var-get total-payments),
    total-payment-volume: (var-get total-payment-volume),
    total-interest-collected: (var-get total-interest-collected),
    total-late-fees: (var-get total-late-fees),
    next-payment-id: (var-get next-payment-id)
  }
)

;; Calculate remaining balance after payment
(define-read-only (calculate-remaining-balance (mortgage-id uint))
  (match (map-get? payment-schedules mortgage-id)
    schedule (- (* (get monthly-payment schedule) (get payments-remaining schedule))
                (get total-paid schedule))
    u0
  )
)

;; Private helper functions

;; Update payment schedule after payment
(define-private (update-payment-schedule 
  (mortgage-id uint)
  (payment-amount uint)
  (interest-portion uint)
  (principal-portion uint))
  (let
    (
      (schedule (unwrap-panic (map-get? payment-schedules mortgage-id)))
      (current-block-height stacks-block-height)
      (new-payments-remaining (- (get payments-remaining schedule) u1))
      (new-total-paid (+ (get total-paid schedule) payment-amount))
      (new-interest-paid (+ (get interest-paid schedule) interest-portion))
      (new-principal-paid (+ (get principal-paid schedule) principal-portion))
      (new-due-date (+ (get next-due-date schedule) (* BLOCKS-PER-DAY DAYS-PER-MONTH)))
    )
    
    (map-set payment-schedules
      mortgage-id
      {
        monthly-payment: (get monthly-payment schedule),
        next-due-date: new-due-date,
        payments-remaining: new-payments-remaining,
        last-payment-date: (some current-block-height),
        total-paid: new-total-paid,
        interest-paid: new-interest-paid,
        principal-paid: new-principal-paid
      }
    )
    true
  )
)

;; Calculate interest portion of payment (simplified)
(define-private (calculate-interest-portion (mortgage-id uint) (payment-amount uint))
  ;; Simplified calculation - in production, this would be more sophisticated
  (/ payment-amount u3) ;; Assume 1/3 of payment is interest
)

;; Calculate late fee
(define-private (calculate-late-fee (monthly-payment uint))
  (/ (* monthly-payment LATE-FEE-RATE) u100)
)

;; Calculate progressive late fees based on days overdue
(define-private (calculate-progressive-late-fee (amount uint) (days-overdue uint))
  (let
    (
      (base-fee (calculate-late-fee amount))
      (additional-fee (if (> days-overdue u30) 
                       (/ (* amount u10) u100) ;; Additional 10% after 30 days
                       u0))
    )
    (+ base-fee additional-fee)
  )
)

;; Update mortgage payment history
(define-private (update-mortgage-payment-history (mortgage-id uint) (payment-id uint))
  (let
    (
      (current-history (default-to (list) (map-get? mortgage-payments mortgage-id)))
      (new-list (as-max-len? (append current-history payment-id) u360))
    )
    (match new-list
      updated-list (begin (map-set mortgage-payments mortgage-id updated-list) true)
      false
    )
  )
)

;; Update borrower payment history
(define-private (update-borrower-payment-history (borrower principal) (payment-id uint))
  (let
    (
      (current-history (default-to (list) (map-get? borrower-payment-history borrower)))
      (new-list (as-max-len? (append current-history payment-id) u1000))
    )
    (match new-list
      updated-list (begin (map-set borrower-payment-history borrower updated-list) true)
      false
    )
  )
)

