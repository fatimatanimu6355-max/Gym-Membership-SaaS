;; january-resolution-traffic-spike
;; Handles massive membership registration loads during peak enrollment periods (January)
;; Manages capacity constraints, waitlist functionality, and tracks member enrollment patterns

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-already-enrolled (err u101))
(define-constant err-capacity-exceeded (err u102))
(define-constant err-not-enrolled (err u103))
(define-constant err-invalid-tier (err u104))
(define-constant err-waitlist-full (err u105))
(define-constant err-not-on-waitlist (err u106))

;; Maximum capacity for active members
(define-constant max-capacity u10000)
(define-constant max-waitlist-size u5000)

;; Membership tiers
(define-constant tier-basic u1)
(define-constant tier-standard u2)
(define-constant tier-premium u3)

;; Data Variables
(define-data-var total-members uint u0)
(define-data-var waitlist-count uint u0)
(define-data-var peak-season-active bool true)
(define-data-var enrollment-multiplier uint u150) ;; 150% during peak season

;; Member data structure
(define-map members
  principal
  {
    enrollment-date: uint,
    tier: uint,
    check-in-count: uint,
    last-check-in: uint,
    status: (string-ascii 20),
    total-months: uint
  }
)

;; Waitlist data structure
(define-map waitlist
  principal
  {
    join-date: uint,
    requested-tier: uint,
    position: uint
  }
)

;; Analytics tracking
(define-map monthly-enrollments
  uint  ;; month timestamp
  uint  ;; enrollment count
)

(define-map tier-distribution
  uint  ;; tier level
  uint  ;; count of members
)

;; Private Functions

(define-private (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (is-valid-tier (tier uint))
  (or (is-eq tier tier-basic)
      (or (is-eq tier tier-standard)
          (is-eq tier tier-premium)))
)

(define-private (increment-tier-count (tier uint))
  (let
    (
      (current-count (default-to u0 (map-get? tier-distribution tier)))
    )
    (map-set tier-distribution tier (+ current-count u1))
  )
)

(define-private (decrement-tier-count (tier uint))
  (let
    (
      (current-count (default-to u0 (map-get? tier-distribution tier)))
    )
    (if (> current-count u0)
      (map-set tier-distribution tier (- current-count u1))
      false
    )
  )
)

(define-private (record-monthly-enrollment (month uint))
  (let
    (
      (current-count (default-to u0 (map-get? monthly-enrollments month)))
    )
    (map-set monthly-enrollments month (+ current-count u1))
  )
)

;; Public Functions

;; Enroll a new member with specified tier
(define-public (enroll-member (tier uint))
  (let
    (
      (current-members (var-get total-members))
      (current-time stacks-block-height)
    )
    (asserts! (is-valid-tier tier) err-invalid-tier)
    (asserts! (is-none (map-get? members tx-sender)) err-already-enrolled)
    
    (if (< current-members max-capacity)
      (begin
        (map-set members tx-sender {
          enrollment-date: current-time,
          tier: tier,
          check-in-count: u0,
          last-check-in: u0,
          status: "active",
          total-months: u1
        })
        (var-set total-members (+ current-members u1))
        (increment-tier-count tier)
        (record-monthly-enrollment (/ current-time u4320)) ;; Approximate month
        (ok true)
      )
      err-capacity-exceeded
    )
  )
)

;; Add member to waitlist when capacity is exceeded
(define-public (join-waitlist (tier uint))
  (let
    (
      (current-waitlist (var-get waitlist-count))
      (current-time stacks-block-height)
    )
    (asserts! (is-valid-tier tier) err-invalid-tier)
    (asserts! (is-none (map-get? waitlist tx-sender)) err-already-enrolled)
    (asserts! (< current-waitlist max-waitlist-size) err-waitlist-full)
    
    (map-set waitlist tx-sender {
      join-date: current-time,
      requested-tier: tier,
      position: current-waitlist
    })
    (var-set waitlist-count (+ current-waitlist u1))
    (ok true)
  )
)

;; Process waitlist member when capacity opens
(define-public (process-waitlist-member (member principal))
  (let
    (
      (waitlist-entry (unwrap! (map-get? waitlist member) err-not-on-waitlist))
      (tier (get requested-tier waitlist-entry))
      (current-members (var-get total-members))
    )
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (< current-members max-capacity) err-capacity-exceeded)
    
    (map-set members member {
      enrollment-date: stacks-block-height,
      tier: tier,
      check-in-count: u0,
      last-check-in: u0,
      status: "active",
      total-months: u1
    })
    (map-delete waitlist member)
    (var-set total-members (+ current-members u1))
    (var-set waitlist-count (- (var-get waitlist-count) u1))
    (increment-tier-count tier)
    (ok true)
  )
)

;; Record gym check-in
(define-public (check-in)
  (let
    (
      (member-data (unwrap! (map-get? members tx-sender) err-not-enrolled))
      (current-count (get check-in-count member-data))
    )
    (map-set members tx-sender
      (merge member-data {
        check-in-count: (+ current-count u1),
        last-check-in: stacks-block-height
      })
    )
    (ok true)
  )
)

;; Update member status (owner only)
(define-public (update-member-status (member principal) (new-status (string-ascii 20)))
  (let
    (
      (member-data (unwrap! (map-get? members member) err-not-enrolled))
    )
    (asserts! (is-contract-owner) err-owner-only)
    (map-set members member
      (merge member-data { status: new-status })
    )
    (ok true)
  )
)

;; Toggle peak season mode
(define-public (toggle-peak-season (active bool))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (var-set peak-season-active active)
    (if active
      (var-set enrollment-multiplier u150)
      (var-set enrollment-multiplier u100)
    )
    (ok true)
  )
)

;; Upgrade member tier
(define-public (upgrade-tier (new-tier uint))
  (let
    (
      (member-data (unwrap! (map-get? members tx-sender) err-not-enrolled))
      (old-tier (get tier member-data))
    )
    (asserts! (is-valid-tier new-tier) err-invalid-tier)
    (asserts! (> new-tier old-tier) err-invalid-tier)
    
    (map-set members tx-sender
      (merge member-data { tier: new-tier })
    )
    (decrement-tier-count old-tier)
    (increment-tier-count new-tier)
    (ok true)
  )
)

;; Read-only Functions

(define-read-only (get-member-info (member principal))
  (map-get? members member)
)

(define-read-only (get-waitlist-info (member principal))
  (map-get? waitlist member)
)

(define-read-only (get-current-capacity)
  (var-get total-members)
)

(define-read-only (get-waitlist-size)
  (var-get waitlist-count)
)

(define-read-only (is-peak-season)
  (var-get peak-season-active)
)

(define-read-only (get-tier-count (tier uint))
  (default-to u0 (map-get? tier-distribution tier))
)

(define-read-only (get-monthly-enrollments (month uint))
  (default-to u0 (map-get? monthly-enrollments month))
)

(define-read-only (get-enrollment-multiplier)
  (var-get enrollment-multiplier)
)

(define-read-only (is-member-enrolled (member principal))
  (is-some (map-get? members member))
)

(define-read-only (get-available-capacity)
  (- max-capacity (var-get total-members))
)

