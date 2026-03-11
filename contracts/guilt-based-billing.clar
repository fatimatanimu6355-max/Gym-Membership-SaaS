;; guilt-based-billing
;; Dynamic billing system that charges more the less members use their membership
;; Implements usage-aware pricing where inactive members pay progressively higher fees

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-subscribed (err u201))
(define-constant err-already-subscribed (err u202))
(define-constant err-insufficient-payment (err u203))
(define-constant err-invalid-tier (err u204))
(define-constant err-billing-cycle-active (err u205))
(define-constant err-no-payment-due (err u206))

;; Base fees in microSTX (1 STX = 1000000 microSTX)
(define-constant base-fee-basic u50000000) ;; 50 STX
(define-constant base-fee-standard u75000000) ;; 75 STX
(define-constant base-fee-premium u100000000) ;; 100 STX

;; Usage thresholds and multipliers
(define-constant high-activity-threshold u12) ;; 12+ check-ins per month
(define-constant medium-activity-threshold u6) ;; 6-11 check-ins
(define-constant low-activity-threshold u2) ;; 2-5 check-ins
;; Below 2 is inactive

(define-constant discount-multiplier u80) ;; 80% for high activity
(define-constant normal-multiplier u100) ;; 100% for medium activity
(define-constant guilt-multiplier-low u120) ;; 120% for low activity
(define-constant guilt-multiplier-inactive u150) ;; 150% for inactive

;; Billing cycle duration (in blocks, ~1 month = 4320 blocks)
(define-constant billing-cycle-blocks u4320)

;; Data Variables
(define-data-var total-subscribers uint u0)
(define-data-var total-revenue uint u0)

;; Subscription data structure
(define-map subscriptions
  principal
  {
    tier: uint,
    start-date: uint,
    last-billing-date: uint,
    next-billing-date: uint,
    monthly-check-ins: uint,
    total-paid: uint,
    billing-cycle: uint,
    status: (string-ascii 20),
    consecutive-inactive-months: uint
  }
)

;; Check-in tracking for current billing cycle
(define-map check-in-history
  { member: principal, cycle: uint }
  { count: uint, last-check-in: uint }
)

;; Payment history
(define-map payment-records
  { member: principal, cycle: uint }
  { amount: uint, timestamp: uint, multiplier: uint }
)

;; Billing statistics
(define-map tier-revenue
  uint ;; tier
  uint ;; total revenue
)

;; Private Functions

(define-private (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (get-base-fee (tier uint))
  (if (is-eq tier u1)
    base-fee-basic
    (if (is-eq tier u2)
      base-fee-standard
      base-fee-premium
    )
  )
)

(define-private (calculate-multiplier (check-ins uint))
  (if (>= check-ins high-activity-threshold)
    discount-multiplier
    (if (>= check-ins medium-activity-threshold)
      normal-multiplier
      (if (>= check-ins low-activity-threshold)
        guilt-multiplier-low
        guilt-multiplier-inactive
      )
    )
  )
)

(define-private (calculate-billing-amount (tier uint) (check-ins uint))
  (let
    (
      (base-fee (get-base-fee tier))
      (multiplier (calculate-multiplier check-ins))
    )
    (/ (* base-fee multiplier) u100)
  )
)

(define-private (update-tier-revenue (tier uint) (amount uint))
  (let
    (
      (current-revenue (default-to u0 (map-get? tier-revenue tier)))
    )
    (map-set tier-revenue tier (+ current-revenue amount))
  )
)

;; Public Functions

;; Subscribe to membership
(define-public (subscribe (tier uint))
  (let
    (
      (current-time stacks-block-height)
    )
    (asserts! (or (is-eq tier u1) (or (is-eq tier u2) (is-eq tier u3))) err-invalid-tier)
    (asserts! (is-none (map-get? subscriptions tx-sender)) err-already-subscribed)
    
    (map-set subscriptions tx-sender {
      tier: tier,
      start-date: current-time,
      last-billing-date: current-time,
      next-billing-date: (+ current-time billing-cycle-blocks),
      monthly-check-ins: u0,
      total-paid: u0,
      billing-cycle: u1,
      status: "active",
      consecutive-inactive-months: u0
    })
    
    (map-set check-in-history 
      { member: tx-sender, cycle: u1 }
      { count: u0, last-check-in: u0 }
    )
    
    (var-set total-subscribers (+ (var-get total-subscribers) u1))
    (ok true)
  )
)

;; Record a gym check-in
(define-public (check-in)
  (let
    (
      (subscription (unwrap! (map-get? subscriptions tx-sender) err-not-subscribed))
      (current-cycle (get billing-cycle subscription))
      (check-in-data (default-to 
        { count: u0, last-check-in: u0 }
        (map-get? check-in-history { member: tx-sender, cycle: current-cycle })
      ))
      (new-count (+ (get count check-in-data) u1))
    )
    (map-set check-in-history
      { member: tx-sender, cycle: current-cycle }
      { count: new-count, last-check-in: stacks-block-height }
    )
    
    (map-set subscriptions tx-sender
      (merge subscription { monthly-check-ins: new-count })
    )
    
    (ok new-count)
  )
)

;; Process monthly billing
(define-public (process-billing)
  (let
    (
      (subscription (unwrap! (map-get? subscriptions tx-sender) err-not-subscribed))
      (current-time stacks-block-height)
      (next-billing (get next-billing-date subscription))
    )
    (asserts! (>= current-time next-billing) err-no-payment-due)
    
    (let
      (
        (tier (get tier subscription))
        (check-ins (get monthly-check-ins subscription))
        (current-cycle (get billing-cycle subscription))
        (billing-amount (calculate-billing-amount tier check-ins))
        (multiplier (calculate-multiplier check-ins))
        (new-inactive-months (if (< check-ins low-activity-threshold)
          (+ (get consecutive-inactive-months subscription) u1)
          u0
        ))
      )
      
      ;; Record payment
      (map-set payment-records
        { member: tx-sender, cycle: current-cycle }
        { amount: billing-amount, timestamp: current-time, multiplier: multiplier }
      )
      
      ;; Update subscription
      (map-set subscriptions tx-sender {
        tier: tier,
        start-date: (get start-date subscription),
        last-billing-date: current-time,
        next-billing-date: (+ current-time billing-cycle-blocks),
        monthly-check-ins: u0,
        total-paid: (+ (get total-paid subscription) billing-amount),
        billing-cycle: (+ current-cycle u1),
        status: (get status subscription),
        consecutive-inactive-months: new-inactive-months
      })
      
      ;; Initialize next cycle check-ins
      (map-set check-in-history
        { member: tx-sender, cycle: (+ current-cycle u1) }
        { count: u0, last-check-in: u0 }
      )
      
      ;; Update statistics
      (var-set total-revenue (+ (var-get total-revenue) billing-amount))
      (update-tier-revenue tier billing-amount)
      
      (ok billing-amount)
    )
  )
)

;; Cancel subscription
(define-public (cancel-subscription)
  (let
    (
      (subscription (unwrap! (map-get? subscriptions tx-sender) err-not-subscribed))
    )
    (map-set subscriptions tx-sender
      (merge subscription { status: "cancelled" })
    )
    (var-set total-subscribers (- (var-get total-subscribers) u1))
    (ok true)
  )
)

;; Reactivate subscription
(define-public (reactivate-subscription)
  (let
    (
      (subscription (unwrap! (map-get? subscriptions tx-sender) err-not-subscribed))
    )
    (map-set subscriptions tx-sender
      (merge subscription { 
        status: "active",
        next-billing-date: (+ stacks-block-height billing-cycle-blocks)
      })
    )
    (var-set total-subscribers (+ (var-get total-subscribers) u1))
    (ok true)
  )
)

;; Upgrade tier
(define-public (upgrade-tier (new-tier uint))
  (let
    (
      (subscription (unwrap! (map-get? subscriptions tx-sender) err-not-subscribed))
      (old-tier (get tier subscription))
    )
    (asserts! (or (is-eq new-tier u1) (or (is-eq new-tier u2) (is-eq new-tier u3))) err-invalid-tier)
    (asserts! (> new-tier old-tier) err-invalid-tier)
    
    (map-set subscriptions tx-sender
      (merge subscription { tier: new-tier })
    )
    (ok true)
  )
)

;; Read-only Functions

(define-read-only (get-subscription (member principal))
  (map-get? subscriptions member)
)

(define-read-only (get-billing-rate (member principal))
  (match (map-get? subscriptions member)
    subscription
      (let
        (
          (tier (get tier subscription))
          (check-ins (get monthly-check-ins subscription))
        )
        (ok (calculate-billing-amount tier check-ins))
      )
    err-not-subscribed
  )
)

(define-read-only (get-check-in-count (member principal) (cycle uint))
  (match (map-get? check-in-history { member: member, cycle: cycle })
    data (ok (get count data))
    (ok u0)
  )
)

(define-read-only (get-payment-record (member principal) (cycle uint))
  (map-get? payment-records { member: member, cycle: cycle })
)

(define-read-only (get-total-subscribers)
  (var-get total-subscribers)
)

(define-read-only (get-total-revenue)
  (var-get total-revenue)
)

(define-read-only (get-tier-revenue (tier uint))
  (default-to u0 (map-get? tier-revenue tier))
)

(define-read-only (calculate-current-rate (tier uint) (check-ins uint))
  (ok (calculate-billing-amount tier check-ins))
)

(define-read-only (get-usage-multiplier (check-ins uint))
  (ok (calculate-multiplier check-ins))
)

