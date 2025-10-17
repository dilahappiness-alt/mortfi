
A blockchain-based decentralized mortgage registry system built on Stacks, enabling transparent and secure property loan management through smart contracts.

## Overview

MortFi revolutionizes the traditional mortgage industry by providing a decentralized, transparent, and immutable registry for property loans. The system enables secure mortgage origination, payment processing, and loan lifecycle management on the blockchain.

## Features

### Core Functionality
- **Property Registration**: Secure on-chain registration of properties with unique identifiers
- **Mortgage Origination**: Create and manage mortgage loans with customizable terms
- **Payment Processing**: Automated payment tracking and interest calculations
- **Loan Status Management**: Real-time monitoring of loan performance and status
- **Ownership Transfer**: Secure transfer of mortgage ownership and rights

### Key Benefits
- **Transparency**: All mortgage data is publicly auditable on the blockchain
- **Security**: Cryptographic security ensures data integrity and prevents fraud
- **Efficiency**: Automated processes reduce manual intervention and errors
- **Accessibility**: Global access to mortgage services without traditional banking barriers
- **Immutability**: Permanent record of all mortgage transactions and payments

## Smart Contracts

### 1. Mortgage Registry (`mortgage-registry.clar`)
The main contract handling:
- Property registration and management
- Mortgage loan creation and tracking
- Ownership and lien management
- Loan status updates and validation
- Access control and permissions

### 2. Payment Processor (`payment-processor.clar`)
Secondary contract for:
- Payment collection and processing
- Interest rate calculations
- Payment schedule management
- Default detection and handling
- Payment history tracking

## Data Structures

### Property
- Property ID (unique identifier)
- Property address and description
- Current owner principal
- Assessed value
- Registration timestamp

### Mortgage
- Mortgage ID (unique identifier)
- Property reference
- Borrower and lender principals
- Loan amount and terms
- Interest rate and payment schedule
- Current balance and status
- Creation and due dates

### Payment
- Payment ID and mortgage reference
- Payment amount and timestamp
- Interest and principal breakdown
- Payment method and status

## Usage Examples

### Register a Property
```clarity
(register-property "123 Main St, City, State" u1000000)
```

### Create a Mortgage
```clarity
(create-mortgage u1 u800000 u500 u360 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### Make a Payment
```clarity
(make-payment u1 u2500)
```

### Check Loan Status
```clarity
(get-mortgage-status u1)
```

## Installation & Setup

1. **Prerequisites**
   - Install [Clarinet](https://docs.hiro.so/clarinet/)
   - Node.js and npm (for testing)

2. **Clone and Setup**
   ```bash
   git clone <repository-url>
   cd mortfi
   npm install
   ```

3. **Development**
   ```bash
   clarinet check              # Validate contracts
   clarinet test               # Run test suite
   clarinet console            # Interactive development
   ```

## Testing

The project includes comprehensive tests covering:
- Property registration scenarios
- Mortgage creation and validation
- Payment processing workflows
- Error handling and edge cases
- Access control and permissions

Run tests with:
```bash
clarinet test
```

## Security Considerations

- **Access Control**: Proper validation of principals and permissions
- **Input Validation**: Comprehensive checks for all user inputs
- **State Management**: Careful handling of contract state transitions
- **Error Handling**: Graceful failure modes and informative error messages

## Future Enhancements

- Integration with external property valuation APIs
- Multi-signature support for institutional lenders
- Automated escrow and insurance management
- Cross-chain compatibility for broader adoption
- Advanced analytics and reporting features

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes with tests
4. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Contact

For questions, suggestions, or support, please open an issue on GitHub or contact the development team.

---

**Disclaimer**: This software is experimental and should be thoroughly tested before use in production environments. Users are responsible for compliance with applicable laws and regulations.
