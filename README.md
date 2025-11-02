
A blockchain-based system for managing and automating financial support for elderly citizens through transparent allowance and health stipend disbursements.

## Overview

The Elder Care Fund smart contract provides a decentralized solution for managing elder care financial assistance. It handles registration of elderly beneficiaries, tracks their eligibility status, and automates the distribution of monthly allowances and health-related stipends.

## Core Features

### Beneficiary Management
- Register elderly citizens with personal details and verification status
- Track age, health condition, and eligibility criteria
- Update beneficiary information as needed
- Deactivate accounts when necessary

### Automated Disbursements
- Monthly allowance distribution based on eligibility
- Health stipend allocation for medical expenses
- Emergency fund access for urgent needs
- Transparent tracking of all payments

### Fund Administration
- Deposit funds into the contract treasury
- Set monthly allowance and stipend amounts
- Manage beneficiary eligibility requirements
- Track total distributions and remaining balance

### Access Control
- Contract owner administrative privileges
- Authorized caregivers can request stipends
- Beneficiaries can check their payment history
- Public transparency for fund movements

## Technical Specifications

- **Platform**: Stacks Blockchain
- **Language**: Clarity
- **Development Tool**: Clarinet CLI

## Data Structures

The contract maintains records for:
- Beneficiary profiles with age and health status
- Payment history and disbursement schedules
- Fund balance and allocation limits
- Emergency request tracking

## Security Features

- Owner-only administrative functions
- Beneficiary verification before disbursement
- Balance checks before all transfers
- Immutable payment records

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Basic understanding of Clarity language

### Installation

```bash
cd elder-care-fund
clarinet check
```

### Testing

```bash
clarinet test
```

## Usage Examples

### Register a Beneficiary
Only the contract owner can register new elderly citizens into the system.

### Process Monthly Allowance
Eligible beneficiaries automatically receive their monthly allowance.

### Request Health Stipend
Beneficiaries or authorized caregivers can request additional health-related funds.

### Check Payment History
Anyone can verify the transparency of fund distributions.

## Contract Functions

- `register-beneficiary`: Add new elderly citizen to the system
- `disburse-monthly-allowance`: Send scheduled monthly payment
- `request-health-stipend`: Apply for medical expense coverage
- `deposit-funds`: Add money to the contract treasury
- `update-allowance-amount`: Modify monthly payment amounts
- `deactivate-beneficiary`: Remove beneficiary from active status
- `get-beneficiary-info`: Retrieve beneficiary details
- `get-payment-history`: View disbursement records

## Future Enhancements

- Integration with healthcare providers
- Automatic age verification systems
- Multi-signature approval for large stipends
- Scheduled recurring payments
- Family member notification system

## License

MIT License

## Contributing

This is a demonstration smart contract. Always conduct thorough security audits before deploying to production.
