;; Elder Care Fund Smart Contract
;; A decentralized system for managing financial support to elderly citizens
;; Automates monthly allowances and health stipend disbursements

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-funds (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-not-eligible (err u105))
(define-constant err-already-disbursed (err u106))
(define-constant err-invalid-age (err u107))
(define-constant err-inactive-beneficiary (err u108))
(define-constant err-invalid-stipend (err u109))
(define-constant err-monthly-limit-exceeded (err u110))
(define-constant err-unauthorized (err u111))
(define-constant err-invalid-health-score (err u112))

(define-constant minimum-age u60)
(define-constant maximum-monthly-stipend u5000000)
(define-constant emergency-threshold u3000000)

;; Data Variables
(define-data-var fund-balance uint u0)
(define-data-var default-monthly-allowance uint u1000000)
(define-data-var default-health-stipend uint u500000)
(define-data-var total-beneficiaries uint u0)
(define-data-var total-disbursed uint u0)
(define-data-var contract-active bool true)
(define-data-var minimum-health-score uint u50)

;; Data Maps
(define-map beneficiaries
  principal
  {
    name: (string-ascii 100),
    age: uint,
    registration-block: uint,
    is-active: bool,
    health-score: uint,
    monthly-allowance: uint,
    total-received: uint,
    last-disbursement-block: uint,
    emergency-contact: principal,
    verification-status: bool
  }
)

(define-map disbursement-history
  { beneficiary: principal, disbursement-id: uint }
  {
    amount: uint,
    disbursement-type: (string-ascii 20),
    block-height: uint,
    processed-by: principal,
    notes: (string-ascii 200)
  }
)

(define-map monthly-disbursement-tracker
  { beneficiary: principal, month: uint, year: uint }
  {
    amount-disbursed: uint,
    allowance-paid: bool,
    stipend-count: uint,
    last-updated: uint
  }
)

(define-map health-stipend-requests
  { beneficiary: principal, request-id: uint }
  {
    amount: uint,
    reason: (string-ascii 200),
    request-block: uint,
    approved: bool,
    processed: bool,
    approver: (optional principal)
  }
)

(define-map beneficiary-disbursement-count
  principal
  uint
)

(define-map authorized-caregivers
  { beneficiary: principal, caregiver: principal }
  bool
)

(define-map emergency-fund-requests
  { beneficiary: principal, request-id: uint }
  {
    amount: uint,
    approved: bool,
    disbursed: bool,
    request-timestamp: uint
  }
)

;; Private Functions
(define-private (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

(define-read-only (get-current-month)
  (/ stacks-block-height u4320)
)

(define-read-only (get-current-year)
  (/ stacks-block-height u51840)
)

(define-private (calculate-disbursement-id (beneficiary principal))
  (default-to u0 (map-get? beneficiary-disbursement-count beneficiary))
)

(define-private (increment-disbursement-count (beneficiary principal))
  (let
    (
      (current-count (calculate-disbursement-id beneficiary))
      (new-count (+ current-count u1))
    )
    (map-set beneficiary-disbursement-count beneficiary new-count)
    new-count
  )
)

(define-private (validate-beneficiary-active (beneficiary principal))
  (match (map-get? beneficiaries beneficiary)
    beneficiary-data (ok (get is-active beneficiary-data))
    err-not-found
  )
)

(define-private (has-sufficient-balance (amount uint))
  (>= (var-get fund-balance) amount)
)

(define-private (deduct-from-balance (amount uint))
  (begin
    (var-set fund-balance (- (var-get fund-balance) amount))
    (var-set total-disbursed (+ (var-get total-disbursed) amount))
    true
  )
)

(define-private (check-monthly-limit (beneficiary principal) (additional-amount uint))
  (let
    (
      (current-month (get-current-month))
      (current-year (get-current-year))
      (tracker (default-to 
        { amount-disbursed: u0, allowance-paid: false, stipend-count: u0, last-updated: u0 }
        (map-get? monthly-disbursement-tracker { beneficiary: beneficiary, month: current-month, year: current-year })
      ))
    )
    (<= (+ (get amount-disbursed tracker) additional-amount) maximum-monthly-stipend)
  )
)

(define-private (update-monthly-tracker (beneficiary principal) (amount uint) (is-allowance bool))
  (let
    (
      (current-month (get-current-month))
      (current-year (get-current-year))
      (tracker (default-to 
        { amount-disbursed: u0, allowance-paid: false, stipend-count: u0, last-updated: stacks-block-height }
        (map-get? monthly-disbursement-tracker { beneficiary: beneficiary, month: current-month, year: current-year })
      ))
    )
    (map-set monthly-disbursement-tracker
      { beneficiary: beneficiary, month: current-month, year: current-year }
      {
        amount-disbursed: (+ (get amount-disbursed tracker) amount),
        allowance-paid: (if is-allowance true (get allowance-paid tracker)),
        stipend-count: (if is-allowance (get stipend-count tracker) (+ (get stipend-count tracker) u1)),
        last-updated: stacks-block-height
      }
    )
    true
  )
)

;; Public Functions

(define-public (deposit-funds (amount uint))
  (begin
    (asserts! (> amount u0) err-invalid-amount)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set fund-balance (+ (var-get fund-balance) amount))
    (ok amount)
  )
)

(define-public (register-beneficiary 
  (beneficiary principal) 
  (name (string-ascii 100)) 
  (age uint)
  (health-score uint)
  (emergency-contact principal)
)
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (is-none (map-get? beneficiaries beneficiary)) err-already-exists)
    (asserts! (>= age minimum-age) err-invalid-age)
    (asserts! (<= health-score u100) err-invalid-health-score)
    (map-set beneficiaries beneficiary {
      name: name,
      age: age,
      registration-block: stacks-block-height,
      is-active: true,
      health-score: health-score,
      monthly-allowance: (var-get default-monthly-allowance),
      total-received: u0,
      last-disbursement-block: u0,
      emergency-contact: emergency-contact,
      verification-status: true
    })
    (var-set total-beneficiaries (+ (var-get total-beneficiaries) u1))
    (ok true)
  )
)

(define-public (disburse-monthly-allowance (beneficiary principal))
  (let
    (
      (beneficiary-info (unwrap! (map-get? beneficiaries beneficiary) err-not-found))
      (allowance-amount (get monthly-allowance beneficiary-info))
      (current-month (get-current-month))
      (current-year (get-current-year))
      (tracker (map-get? monthly-disbursement-tracker { beneficiary: beneficiary, month: current-month, year: current-year }))
    )
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (get is-active beneficiary-info) err-inactive-beneficiary)
    (asserts! (get verification-status beneficiary-info) err-not-eligible)
    (asserts! (match tracker
      some-tracker (not (get allowance-paid some-tracker))
      true
    ) err-already-disbursed)
    (asserts! (has-sufficient-balance allowance-amount) err-insufficient-funds)
    
    (try! (as-contract (stx-transfer? allowance-amount tx-sender beneficiary)))
    (deduct-from-balance allowance-amount)
    (update-monthly-tracker beneficiary allowance-amount true)
    
    (let
      (
        (disbursement-id (increment-disbursement-count beneficiary))
      )
      (map-set disbursement-history
        { beneficiary: beneficiary, disbursement-id: disbursement-id }
        {
          amount: allowance-amount,
          disbursement-type: "monthly-allowance",
          block-height: stacks-block-height,
          processed-by: tx-sender,
          notes: "Regular monthly allowance payment"
        }
      )
    )
    
    (map-set beneficiaries beneficiary
      (merge beneficiary-info {
        total-received: (+ (get total-received beneficiary-info) allowance-amount),
        last-disbursement-block: stacks-block-height
      })
    )
    (ok allowance-amount)
  )
)

(define-public (request-health-stipend (beneficiary principal) (amount uint) (reason (string-ascii 200)))
  (let
    (
      (beneficiary-info (unwrap! (map-get? beneficiaries beneficiary) err-not-found))
      (request-id (calculate-disbursement-id beneficiary))
    )
    (asserts! (or (is-eq tx-sender beneficiary) (is-contract-owner)) err-unauthorized)
    (asserts! (get is-active beneficiary-info) err-inactive-beneficiary)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (<= amount (var-get default-health-stipend)) err-invalid-stipend)
    
    (map-set health-stipend-requests
      { beneficiary: beneficiary, request-id: request-id }
      {
        amount: amount,
        reason: reason,
        request-block: stacks-block-height,
        approved: false,
        processed: false,
        approver: none
      }
    )
    (ok request-id)
  )
)

(define-public (approve-health-stipend (beneficiary principal) (request-id uint))
  (let
    (
      (beneficiary-info (unwrap! (map-get? beneficiaries beneficiary) err-not-found))
      (request (unwrap! (map-get? health-stipend-requests { beneficiary: beneficiary, request-id: request-id }) err-not-found))
      (stipend-amount (get amount request))
    )
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (not (get processed request)) err-already-disbursed)
    (asserts! (get is-active beneficiary-info) err-inactive-beneficiary)
    (asserts! (has-sufficient-balance stipend-amount) err-insufficient-funds)
    (asserts! (check-monthly-limit beneficiary stipend-amount) err-monthly-limit-exceeded)
    
    (try! (as-contract (stx-transfer? stipend-amount tx-sender beneficiary)))
    (deduct-from-balance stipend-amount)
    (update-monthly-tracker beneficiary stipend-amount false)
    
    (map-set health-stipend-requests
      { beneficiary: beneficiary, request-id: request-id }
      (merge request {
        approved: true,
        processed: true,
        approver: (some tx-sender)
      })
    )
    
    (let
      (
        (disbursement-id (increment-disbursement-count beneficiary))
      )
      (map-set disbursement-history
        { beneficiary: beneficiary, disbursement-id: disbursement-id }
        {
          amount: stipend-amount,
          disbursement-type: "health-stipend",
          block-height: stacks-block-height,
          processed-by: tx-sender,
          notes: (get reason request)
        }
      )
    )
    
    (map-set beneficiaries beneficiary
      (merge beneficiary-info {
        total-received: (+ (get total-received beneficiary-info) stipend-amount),
        last-disbursement-block: stacks-block-height
      })
    )
    (ok stipend-amount)
  )
)

(define-public (update-beneficiary-allowance (beneficiary principal) (new-allowance uint))
  (let
    (
      (beneficiary-info (unwrap! (map-get? beneficiaries beneficiary) err-not-found))
    )
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (> new-allowance u0) err-invalid-amount)
    (map-set beneficiaries beneficiary
      (merge beneficiary-info { monthly-allowance: new-allowance })
    )
    (ok true)
  )
)

(define-public (update-health-score (beneficiary principal) (new-score uint))
  (let
    (
      (beneficiary-info (unwrap! (map-get? beneficiaries beneficiary) err-not-found))
    )
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (<= new-score u100) err-invalid-health-score)
    (map-set beneficiaries beneficiary
      (merge beneficiary-info { health-score: new-score })
    )
    (ok true)
  )
)

(define-public (deactivate-beneficiary (beneficiary principal))
  (let
    (
      (beneficiary-info (unwrap! (map-get? beneficiaries beneficiary) err-not-found))
    )
    (asserts! (is-contract-owner) err-owner-only)
    (map-set beneficiaries beneficiary
      (merge beneficiary-info { is-active: false })
    )
    (ok true)
  )
)

(define-public (reactivate-beneficiary (beneficiary principal))
  (let
    (
      (beneficiary-info (unwrap! (map-get? beneficiaries beneficiary) err-not-found))
    )
    (asserts! (is-contract-owner) err-owner-only)
    (map-set beneficiaries beneficiary
      (merge beneficiary-info { is-active: true })
    )
    (ok true)
  )
)

(define-public (authorize-caregiver (beneficiary principal) (caregiver principal))
  (begin
    (asserts! (or (is-eq tx-sender beneficiary) (is-contract-owner)) err-unauthorized)
    (map-set authorized-caregivers { beneficiary: beneficiary, caregiver: caregiver } true)
    (ok true)
  )
)

(define-public (revoke-caregiver (beneficiary principal) (caregiver principal))
  (begin
    (asserts! (or (is-eq tx-sender beneficiary) (is-contract-owner)) err-unauthorized)
    (map-set authorized-caregivers { beneficiary: beneficiary, caregiver: caregiver } false)
    (ok true)
  )
)

(define-public (request-emergency-fund (beneficiary principal) (amount uint))
  (let
    (
      (beneficiary-info (unwrap! (map-get? beneficiaries beneficiary) err-not-found))
      (request-id (calculate-disbursement-id beneficiary))
    )
    (asserts! (or (is-eq tx-sender beneficiary) (is-contract-owner)) err-unauthorized)
    (asserts! (get is-active beneficiary-info) err-inactive-beneficiary)
    (asserts! (<= amount emergency-threshold) err-invalid-amount)
    (asserts! (>= (get health-score beneficiary-info) (var-get minimum-health-score)) err-not-eligible)
    
    (map-set emergency-fund-requests
      { beneficiary: beneficiary, request-id: request-id }
      {
        amount: amount,
        approved: false,
        disbursed: false,
        request-timestamp: stacks-block-height
      }
    )
    (ok request-id)
  )
)

(define-public (approve-emergency-fund (beneficiary principal) (request-id uint))
  (let
    (
      (beneficiary-info (unwrap! (map-get? beneficiaries beneficiary) err-not-found))
      (request (unwrap! (map-get? emergency-fund-requests { beneficiary: beneficiary, request-id: request-id }) err-not-found))
      (emergency-amount (get amount request))
    )
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (not (get disbursed request)) err-already-disbursed)
    (asserts! (has-sufficient-balance emergency-amount) err-insufficient-funds)
    
    (try! (as-contract (stx-transfer? emergency-amount tx-sender beneficiary)))
    (deduct-from-balance emergency-amount)
    
    (map-set emergency-fund-requests
      { beneficiary: beneficiary, request-id: request-id }
      (merge request { approved: true, disbursed: true })
    )
    
    (let
      (
        (disbursement-id (increment-disbursement-count beneficiary))
      )
      (map-set disbursement-history
        { beneficiary: beneficiary, disbursement-id: disbursement-id }
        {
          amount: emergency-amount,
          disbursement-type: "emergency-fund",
          block-height: stacks-block-height,
          processed-by: tx-sender,
          notes: "Emergency fund disbursement approved"
        }
      )
    )
    
    (map-set beneficiaries beneficiary
      (merge beneficiary-info {
        total-received: (+ (get total-received beneficiary-info) emergency-amount),
        last-disbursement-block: stacks-block-height
      })
    )
    (ok emergency-amount)
  )
)

(define-public (update-default-allowance (new-amount uint))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (> new-amount u0) err-invalid-amount)
    (var-set default-monthly-allowance new-amount)
    (ok true)
  )
)

(define-public (update-default-stipend (new-amount uint))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (> new-amount u0) err-invalid-amount)
    (var-set default-health-stipend new-amount)
    (ok true)
  )
)

(define-public (toggle-contract-status)
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (var-set contract-active (not (var-get contract-active)))
    (ok (var-get contract-active))
  )
)

;; Read-only Functions

(define-read-only (get-beneficiary-info (beneficiary principal))
  (map-get? beneficiaries beneficiary)
)

(define-read-only (get-fund-balance)
  (ok (var-get fund-balance))
)

(define-read-only (get-total-disbursed)
  (ok (var-get total-disbursed))
)

(define-read-only (get-total-beneficiaries)
  (ok (var-get total-beneficiaries))
)

(define-read-only (get-disbursement-record (beneficiary principal) (disbursement-id uint))
  (map-get? disbursement-history { beneficiary: beneficiary, disbursement-id: disbursement-id })
)

(define-read-only (get-monthly-tracker (beneficiary principal) (month uint) (year uint))
  (map-get? monthly-disbursement-tracker { beneficiary: beneficiary, month: month, year: year })
)

(define-read-only (get-health-stipend-request (beneficiary principal) (request-id uint))
  (map-get? health-stipend-requests { beneficiary: beneficiary, request-id: request-id })
)

(define-read-only (get-emergency-request (beneficiary principal) (request-id uint))
  (map-get? emergency-fund-requests { beneficiary: beneficiary, request-id: request-id })
)

(define-read-only (is-caregiver-authorized (beneficiary principal) (caregiver principal))
  (default-to false (map-get? authorized-caregivers { beneficiary: beneficiary, caregiver: caregiver }))
)

(define-read-only (get-beneficiary-disbursement-count (beneficiary principal))
  (ok (default-to u0 (map-get? beneficiary-disbursement-count beneficiary)))
)

(define-read-only (get-default-allowance)
  (ok (var-get default-monthly-allowance))
)

(define-read-only (get-default-stipend)
  (ok (var-get default-health-stipend))
)

(define-read-only (is-contract-active)
  (ok (var-get contract-active))
)

(define-read-only (get-contract-owner)
  (ok contract-owner)
)

;; title: elder-care-fund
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

