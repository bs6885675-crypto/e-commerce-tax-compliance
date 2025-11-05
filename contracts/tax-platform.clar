;; E-commerce Tax Compliance Platform
;; Nexus determination, tax calculation, filing automation, and audit support

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-rate (err u103))

(define-map tax-entities
  { entity-id: uint }
  {
    provider: principal,
    business-name: (string-ascii 100),
    compliance-status: (string-ascii 20),
    nexus-count: uint,
    last-filing: uint,
    registered-at: uint
  }
)

(define-map nexus-determinations
  { entity-id: uint, jurisdiction-id: uint }
  {
    jurisdiction-name: (string-ascii 50),
    nexus-type: (string-ascii 30),
    tax-rate: uint,
    determination-date: uint,
    active: bool
  }
)

(define-map tax-calculations
  { entity-id: uint, calculation-id: uint }
  {
    transaction-amount: uint,
    tax-amount: uint,
    jurisdiction-id: uint,
    calculation-method: (string-ascii 30),
    calculated-at: uint
  }
)

(define-map audit-records
  { entity-id: uint, audit-id: uint }
  {
    auditor: principal,
    audit-period: (string-ascii 50),
    findings: (string-ascii 200),
    resolution-status: (string-ascii 20),
    conducted-at: uint
  }
)

(define-data-var entity-nonce uint u0)
(define-data-var jurisdiction-nonce uint u0)
(define-data-var calculation-nonce uint u0)
(define-data-var audit-nonce uint u0)

(define-public (register-tax-entity (business-name (string-ascii 100)))
  (let
    (
      (entity-id (var-get entity-nonce))
    )
    (map-set tax-entities
      { entity-id: entity-id }
      {
        provider: tx-sender,
        business-name: business-name,
        compliance-status: "pending",
        nexus-count: u0,
        last-filing: u0,
        registered-at: stacks-block-height
      }
    )
    (var-set entity-nonce (+ entity-id u1))
    (ok entity-id)
  )
)

(define-public (add-nexus-determination (entity-id uint) (jurisdiction-name (string-ascii 50)) (nexus-type (string-ascii 30)) (tax-rate uint))
  (let
    (
      (jurisdiction-id (var-get jurisdiction-nonce))
      (entity (unwrap! (map-get? tax-entities { entity-id: entity-id }) err-not-found))
    )
    (asserts! (<= tax-rate u10000) err-invalid-rate)
    (map-set nexus-determinations
      { entity-id: entity-id, jurisdiction-id: jurisdiction-id }
      {
        jurisdiction-name: jurisdiction-name,
        nexus-type: nexus-type,
        tax-rate: tax-rate,
        determination-date: stacks-block-height,
        active: true
      }
    )
    (map-set tax-entities
      { entity-id: entity-id }
      (merge entity { nexus-count: (+ (get nexus-count entity) u1) })
    )
    (var-set jurisdiction-nonce (+ jurisdiction-id u1))
    (ok jurisdiction-id)
  )
)

(define-public (calculate-tax (entity-id uint) (jurisdiction-id uint) (transaction-amount uint) (calculation-method (string-ascii 30)))
  (let
    (
      (calculation-id (var-get calculation-nonce))
      (entity (unwrap! (map-get? tax-entities { entity-id: entity-id }) err-not-found))
      (nexus (unwrap! (map-get? nexus-determinations { entity-id: entity-id, jurisdiction-id: jurisdiction-id }) err-not-found))
      (tax-amount (/ (* transaction-amount (get tax-rate nexus)) u10000))
    )
    (map-set tax-calculations
      { entity-id: entity-id, calculation-id: calculation-id }
      {
        transaction-amount: transaction-amount,
        tax-amount: tax-amount,
        jurisdiction-id: jurisdiction-id,
        calculation-method: calculation-method,
        calculated-at: stacks-block-height
      }
    )
    (var-set calculation-nonce (+ calculation-id u1))
    (ok tax-amount)
  )
)

(define-public (record-audit (entity-id uint) (audit-period (string-ascii 50)) (findings (string-ascii 200)) (resolution-status (string-ascii 20)))
  (let
    (
      (audit-id (var-get audit-nonce))
      (entity (unwrap! (map-get? tax-entities { entity-id: entity-id }) err-not-found))
    )
    (map-set audit-records
      { entity-id: entity-id, audit-id: audit-id }
      {
        auditor: tx-sender,
        audit-period: audit-period,
        findings: findings,
        resolution-status: resolution-status,
        conducted-at: stacks-block-height
      }
    )
    (var-set audit-nonce (+ audit-id u1))
    (ok audit-id)
  )
)

(define-public (update-compliance-status (entity-id uint) (new-status (string-ascii 20)))
  (let
    (
      (entity (unwrap! (map-get? tax-entities { entity-id: entity-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get provider entity)) err-unauthorized)
    (map-set tax-entities
      { entity-id: entity-id }
      (merge entity { compliance-status: new-status, last-filing: stacks-block-height })
    )
    (ok true)
  )
)

(define-read-only (get-tax-entity (entity-id uint))
  (ok (map-get? tax-entities { entity-id: entity-id }))
)

(define-read-only (get-nexus (entity-id uint) (jurisdiction-id uint))
  (ok (map-get? nexus-determinations { entity-id: entity-id, jurisdiction-id: jurisdiction-id }))
)

(define-read-only (get-calculation (entity-id uint) (calculation-id uint))
  (ok (map-get? tax-calculations { entity-id: entity-id, calculation-id: calculation-id }))
)

(define-read-only (get-audit (entity-id uint) (audit-id uint))
  (ok (map-get? audit-records { entity-id: entity-id, audit-id: audit-id }))
)

(define-read-only (get-entity-count)
  (ok (var-get entity-nonce))
)
