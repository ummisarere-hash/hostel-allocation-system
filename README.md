## Overview

This system provides transparent, automated hostel room allocation for educational institutions. Students can view available rooms, submit allocation requests, make payments, and manage their hostel occupancy on-chain. Administrators can manage room inventory, process applications, handle payments, and maintain occupancy records.

## Features

### Student Features
- Browse available hostel rooms with details (capacity, rent, floor)
- Submit room allocation requests
- Make secure rent payments on-chain
- Check allocation status and payment history
- Request room transfers
- Lodge maintenance complaints

### Administrator Features
- Register and manage hostel rooms
- Process allocation requests (approve/reject)
- Track payment status and collect rent
- Manage room availability and capacity
- Handle room transfers
- View occupancy statistics
- Process maintenance requests

### Core Capabilities
- Multi-room inventory management
- Transparent allocation queue
- Automated payment processing
- Room occupancy tracking
- Dispute resolution mechanism
- Emergency evacuation procedures

## Smart Contract Architecture

The system uses a single comprehensive contract (`hostel-manager`) that handles:
- Room registration and metadata storage
- Student application processing
- Payment collection and verification
- Allocation assignment and tracking
- Transfer and complaint management

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for testing

### Installation

```bash
# Clone and navigate to project
cd hostel-allocation-system

# Check contract syntax
clarinet check

# Run tests
npm test
```

### Contract Deployment

```bash
# Deploy to devnet
clarinet integrate

# Deploy to testnet/mainnet
clarinet publish
```

## Usage Examples

### For Students

**Check available rooms:**
```clarity
(contract-call? .hostel-manager get-room-info u1)
```

**Submit allocation request:**
```clarity
(contract-call? .hostel-manager apply-for-room u1 "John Doe" "Computer Science")
```

**Make payment:**
```clarity
(contract-call? .hostel-manager pay-rent u1)
```

### For Administrators

**Register new room:**
```clarity
(contract-call? .hostel-manager register-room u101 u2 u5000000)
```

**Approve allocation:**
```clarity
(contract-call? .hostel-manager approve-allocation u1)
```

## Data Structures

- **Rooms**: Room number, capacity, occupied count, rent amount, floor, availability
- **Applications**: Student info, room preference, application timestamp, status
- **Allocations**: Student address, room number, allocation date, payment status
- **Payments**: Amount, timestamp, semester period

## Security Considerations

- Only contract owner can register rooms and approve allocations
- Students can only apply for available rooms
- Payment verification before allocation confirmation
- Room capacity limits enforced
- Transfer requests require admin approval

## Development

Built with:
- Clarity smart contract language
- Clarinet development framework
- Stacks blockchain

## License

MIT
