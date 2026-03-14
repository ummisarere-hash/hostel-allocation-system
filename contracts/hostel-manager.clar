;; Hostel Allocation System Smart Contract
;; Manages room allocation, payments, and student housing records

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-room-full (err u103))
(define-constant err-insufficient-payment (err u104))
(define-constant err-not-authorized (err u105))
(define-constant err-invalid-status (err u106))
(define-constant err-room-unavailable (err u107))
(define-constant err-already-allocated (err u108))
(define-constant err-payment-required (err u109))
(define-constant err-invalid-capacity (err u110))
(define-constant err-transfer-failed (err u111))

;; Data Variables
(define-data-var room-id-nonce uint u0)
(define-data-var application-id-nonce uint u0)
(define-data-var allocation-id-nonce uint u0)
(define-data-var complaint-id-nonce uint u0)
(define-data-var total-rooms uint u0)
(define-data-var total-occupied uint u0)
(define-data-var total-revenue uint u0)

;; Data Maps

;; Room Information Storage
(define-map rooms
    { room-id: uint }
    {
        room-number: uint,
        capacity: uint,
        occupied: uint,
        rent-amount: uint,
        floor: uint,
        is-available: bool,
        room-type: (string-ascii 20),
        created-at: uint
    }
)

;; Student Application Records
(define-map applications
    { application-id: uint }
    {
        student: principal,
        room-id: uint,
        student-name: (string-ascii 50),
        student-id: (string-ascii 20),
        department: (string-ascii 30),
        applied-at: uint,
        status: (string-ascii 10)
    }
)

;; Room Allocation Records
(define-map allocations
    { allocation-id: uint }
    {
        student: principal,
        room-id: uint,
        allocated-at: uint,
        payment-status: bool,
        semester: (string-ascii 20),
        check-in-date: uint,
        is-active: bool
    }
)

;; Student to Allocation Mapping
(define-map student-allocations
    { student: principal }
    { allocation-id: uint }
)

;; Payment Records
(define-map payments
    { payment-id: uint }
    {
        student: principal,
        allocation-id: uint,
        amount: uint,
        paid-at: uint,
        semester: (string-ascii 20),
        payment-method: (string-ascii 20)
    }
)

;; Complaint/Maintenance Records
(define-map complaints
    { complaint-id: uint }
    {
        student: principal,
        room-id: uint,
        description: (string-ascii 200),
        filed-at: uint,
        status: (string-ascii 15),
        resolved-at: (optional uint)
    }
)

;; Room Waitlist
(define-map waitlist
    { position: uint }
    {
        student: principal,
        room-id: uint,
        joined-at: uint
    }
)

;; Transfer Requests
(define-map transfer-requests
    { request-id: uint }
    {
        student: principal,
        from-room: uint,
        to-room: uint,
        reason: (string-ascii 150),
        requested-at: uint,
        status: (string-ascii 10)
    }
)

;; Payment Counter
(define-data-var payment-id-nonce uint u0)
(define-data-var transfer-request-nonce uint u0)
(define-data-var waitlist-position-nonce uint u0)

;; Read-Only Functions

;; Get room information
(define-read-only (get-room-info (room-id uint))
    (map-get? rooms { room-id: room-id })
)

;; Get application details
(define-read-only (get-application (application-id uint))
    (map-get? applications { application-id: application-id })
)

;; Get allocation details
(define-read-only (get-allocation (allocation-id uint))
    (map-get? allocations { allocation-id: allocation-id })
)

;; Get student's current allocation
(define-read-only (get-student-allocation (student principal))
    (match (map-get? student-allocations { student: student })
        allocation-data (map-get? allocations { allocation-id: (get allocation-id allocation-data) })
        none
    )
)

;; Get complaint details
(define-read-only (get-complaint (complaint-id uint))
    (map-get? complaints { complaint-id: complaint-id })
)

;; Get total statistics
(define-read-only (get-system-stats)
    {
        total-rooms: (var-get total-rooms),
        total-occupied: (var-get total-occupied),
        total-revenue: (var-get total-revenue),
        occupancy-rate: (if (> (var-get total-rooms) u0)
            (/ (* (var-get total-occupied) u100) (var-get total-rooms))
            u0
        )
    }
)

;; Get transfer request
(define-read-only (get-transfer-request (request-id uint))
    (map-get? transfer-requests { request-id: request-id })
)

;; Check if room is available
(define-read-only (is-room-available (room-id uint))
    (match (map-get? rooms { room-id: room-id })
        room-data
        (and 
            (get is-available room-data)
            (< (get occupied room-data) (get capacity room-data))
        )
        false
    )
)

;; Public Functions

;; Register a new hostel room (Admin only)
(define-public (register-room (room-number uint) (capacity uint) (rent-amount uint) (floor uint) (room-type (string-ascii 20)))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> capacity u0) err-invalid-capacity)
        
        (let ((new-room-id (+ (var-get room-id-nonce) u1)))
            (map-set rooms
                { room-id: new-room-id }
                {
                    room-number: room-number,
                    capacity: capacity,
                    occupied: u0,
                    rent-amount: rent-amount,
                    floor: floor,
                    is-available: true,
                    room-type: room-type,
                    created-at: stacks-block-height
                }
            )
            (var-set room-id-nonce new-room-id)
            (var-set total-rooms (+ (var-get total-rooms) u1))
            (ok new-room-id)
        )
    )
)

;; Submit room allocation application
(define-public (apply-for-room (room-id uint) (student-name (string-ascii 50)) (student-id (string-ascii 20)) (department (string-ascii 30)))
    (let
        (
            (new-application-id (+ (var-get application-id-nonce) u1))
            (room-data (unwrap! (map-get? rooms { room-id: room-id }) err-not-found))
        )
        (asserts! (get is-available room-data) err-room-unavailable)
        (asserts! (< (get occupied room-data) (get capacity room-data)) err-room-full)
        (asserts! (is-none (map-get? student-allocations { student: tx-sender })) err-already-allocated)
        
        (map-set applications
            { application-id: new-application-id }
            {
                student: tx-sender,
                room-id: room-id,
                student-name: student-name,
                student-id: student-id,
                department: department,
                applied-at: stacks-block-height,
                status: "pending"
            }
        )
        (var-set application-id-nonce new-application-id)
        (ok new-application-id)
    )
)

;; Approve allocation (Admin only)
(define-public (approve-allocation (application-id uint))
    (let
        (
            (application (unwrap! (map-get? applications { application-id: application-id }) err-not-found))
            (room-id (get room-id application))
            (student (get student application))
            (room-data (unwrap! (map-get? rooms { room-id: room-id }) err-not-found))
            (new-allocation-id (+ (var-get allocation-id-nonce) u1))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-eq (get status application) "pending") err-invalid-status)
        (asserts! (< (get occupied room-data) (get capacity room-data)) err-room-full)
        
        ;; Create allocation record
        (map-set allocations
            { allocation-id: new-allocation-id }
            {
                student: student,
                room-id: room-id,
                allocated-at: stacks-block-height,
                payment-status: false,
                semester: "Fall-2024",
                check-in-date: u0,
                is-active: true
            }
        )
        
        ;; Update student allocation mapping
        (map-set student-allocations
            { student: student }
            { allocation-id: new-allocation-id }
        )
        
        ;; Update application status
        (map-set applications
            { application-id: application-id }
            (merge application { status: "approved" })
        )
        
        ;; Update room occupancy
        (map-set rooms
            { room-id: room-id }
            (merge room-data { occupied: (+ (get occupied room-data) u1) })
        )
        
        (var-set allocation-id-nonce new-allocation-id)
        (var-set total-occupied (+ (var-get total-occupied) u1))
        (ok new-allocation-id)
    )
)

;; Reject allocation (Admin only)
(define-public (reject-allocation (application-id uint) (reason (string-ascii 100)))
    (let
        (
            (application (unwrap! (map-get? applications { application-id: application-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-eq (get status application) "pending") err-invalid-status)
        
        (map-set applications
            { application-id: application-id }
            (merge application { status: "rejected" })
        )
        (ok true)
    )
)

;; Make rent payment
(define-public (pay-rent (allocation-id uint))
    (let
        (
            (allocation (unwrap! (map-get? allocations { allocation-id: allocation-id }) err-not-found))
            (room-data (unwrap! (map-get? rooms { room-id: (get room-id allocation) }) err-not-found))
            (rent-amount (get rent-amount room-data))
            (new-payment-id (+ (var-get payment-id-nonce) u1))
        )
        (asserts! (is-eq tx-sender (get student allocation)) err-not-authorized)
        (asserts! (get is-active allocation) err-invalid-status)
        
        ;; Transfer payment to contract
        (try! (stx-transfer? rent-amount tx-sender contract-owner))
        
        ;; Record payment
        (map-set payments
            { payment-id: new-payment-id }
            {
                student: tx-sender,
                allocation-id: allocation-id,
                amount: rent-amount,
                paid-at: stacks-block-height,
                semester: (get semester allocation),
                payment-method: "stx"
            }
        )
        
        ;; Update allocation payment status
        (map-set allocations
            { allocation-id: allocation-id }
            (merge allocation { payment-status: true })
        )
        
        (var-set payment-id-nonce new-payment-id)
        (var-set total-revenue (+ (var-get total-revenue) rent-amount))
        (ok new-payment-id)
    )
)

;; Submit maintenance complaint
(define-public (file-complaint (room-id uint) (description (string-ascii 200)))
    (let
        (
            (student-allocation-data (unwrap! (map-get? student-allocations { student: tx-sender }) err-not-authorized))
            (allocation (unwrap! (map-get? allocations { allocation-id: (get allocation-id student-allocation-data) }) err-not-found))
            (new-complaint-id (+ (var-get complaint-id-nonce) u1))
        )
        (asserts! (is-eq (get room-id allocation) room-id) err-not-authorized)
        
        (map-set complaints
            { complaint-id: new-complaint-id }
            {
                student: tx-sender,
                room-id: room-id,
                description: description,
                filed-at: stacks-block-height,
                status: "open",
                resolved-at: none
            }
        )
        (var-set complaint-id-nonce new-complaint-id)
        (ok new-complaint-id)
    )
)

;; Resolve complaint (Admin only)
(define-public (resolve-complaint (complaint-id uint))
    (let
        (
            (complaint (unwrap! (map-get? complaints { complaint-id: complaint-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-eq (get status complaint) "open") err-invalid-status)
        
        (map-set complaints
            { complaint-id: complaint-id }
            (merge complaint { 
                status: "resolved",
                resolved-at: (some stacks-block-height)
            })
        )
        (ok true)
    )
)

;; Request room transfer
(define-public (request-transfer (to-room-id uint) (reason (string-ascii 150)))
    (let
        (
            (student-allocation-data (unwrap! (map-get? student-allocations { student: tx-sender }) err-not-authorized))
            (allocation (unwrap! (map-get? allocations { allocation-id: (get allocation-id student-allocation-data) }) err-not-found))
            (from-room-id (get room-id allocation))
            (new-request-id (+ (var-get transfer-request-nonce) u1))
            (target-room (unwrap! (map-get? rooms { room-id: to-room-id }) err-not-found))
        )
        (asserts! (get is-active allocation) err-invalid-status)
        (asserts! (< (get occupied target-room) (get capacity target-room)) err-room-full)
        
        (map-set transfer-requests
            { request-id: new-request-id }
            {
                student: tx-sender,
                from-room: from-room-id,
                to-room: to-room-id,
                reason: reason,
                requested-at: stacks-block-height,
                status: "pending"
            }
        )
        (var-set transfer-request-nonce new-request-id)
        (ok new-request-id)
    )
)

;; Approve transfer request (Admin only)
(define-public (approve-transfer (request-id uint))
    (let
        (
            (transfer-req (unwrap! (map-get? transfer-requests { request-id: request-id }) err-not-found))
            (student (get student transfer-req))
            (from-room-id (get from-room transfer-req))
            (to-room-id (get to-room transfer-req))
            (student-allocation-data (unwrap! (map-get? student-allocations { student: student }) err-not-found))
            (allocation (unwrap! (map-get? allocations { allocation-id: (get allocation-id student-allocation-data) }) err-not-found))
            (from-room (unwrap! (map-get? rooms { room-id: from-room-id }) err-not-found))
            (to-room (unwrap! (map-get? rooms { room-id: to-room-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-eq (get status transfer-req) "pending") err-invalid-status)
        (asserts! (< (get occupied to-room) (get capacity to-room)) err-room-full)
        
        ;; Update allocation room
        (map-set allocations
            { allocation-id: (get allocation-id student-allocation-data) }
            (merge allocation { room-id: to-room-id })
        )
        
        ;; Update from-room occupancy
        (map-set rooms
            { room-id: from-room-id }
            (merge from-room { occupied: (- (get occupied from-room) u1) })
        )
        
        ;; Update to-room occupancy
        (map-set rooms
            { room-id: to-room-id }
            (merge to-room { occupied: (+ (get occupied to-room) u1) })
        )
        
        ;; Update transfer request status
        (map-set transfer-requests
            { request-id: request-id }
            (merge transfer-req { status: "approved" })
        )
        (ok true)
    )
)

;; Check out from hostel (Admin only)
(define-public (process-checkout (student principal))
    (let
        (
            (student-allocation-data (unwrap! (map-get? student-allocations { student: student }) err-not-found))
            (allocation (unwrap! (map-get? allocations { allocation-id: (get allocation-id student-allocation-data) }) err-not-found))
            (room-id (get room-id allocation))
            (room-data (unwrap! (map-get? rooms { room-id: room-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (get is-active allocation) err-invalid-status)
        
        ;; Deactivate allocation
        (map-set allocations
            { allocation-id: (get allocation-id student-allocation-data) }
            (merge allocation { is-active: false })
        )
        
        ;; Update room occupancy
        (map-set rooms
            { room-id: room-id }
            (merge room-data { occupied: (- (get occupied room-data) u1) })
        )
        
        (var-set total-occupied (- (var-get total-occupied) u1))
        (ok true)
    )
)

;; Update room availability (Admin only)
(define-public (toggle-room-availability (room-id uint))
    (let
        (
            (room-data (unwrap! (map-get? rooms { room-id: room-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (map-set rooms
            { room-id: room-id }
            (merge room-data { is-available: (not (get is-available room-data)) })
        )
        (ok true)
    )
)

;; title: hostel-manager
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

