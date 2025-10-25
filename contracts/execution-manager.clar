;; Execution Manager Contract
;; Manages document execution, signatures, and version control

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-invalid-input (err u203))
(define-constant err-unauthorized (err u204))
(define-constant err-already-signed (err u205))
(define-constant err-not-finalized (err u206))
(define-constant err-invalid-status (err u207))

;; Data Variables
(define-data-var document-nonce uint u0)
(define-data-var signature-nonce uint u0)
(define-data-var version-nonce uint u0)
(define-data-var audit-nonce uint u0)

;; Document Status
(define-constant status-draft u1)
(define-constant status-pending-signatures u2)
(define-constant status-executed u3)
(define-constant status-cancelled u4)
(define-constant status-expired u5)

;; Signature Status
(define-constant sig-status-pending u1)
(define-constant sig-status-signed u2)
(define-constant sig-status-declined u3)

;; Access Levels
(define-constant access-read u1)
(define-constant access-write u2)
(define-constant access-admin u3)

;; Data Maps
(define-map documents
  { document-id: uint }
  {
    creator: principal,
    template-id: uint,
    title: (string-utf8 200),
    content-hash: (buff 32),
    status: uint,
    required-signers: (list 10 principal),
    created-at: uint,
    updated-at: uint,
    executed-at: (optional uint),
    expiration-date: (optional uint),
    is-notarized: bool,
    notary: (optional principal),
    current-version: uint
  }
)

(define-map signatures
  { document-id: uint, signer: principal }
  {
    signature-hash: (buff 64),
    status: uint,
    signed-at: (optional uint),
    signature-order: uint,
    ip-address-hash: (buff 32),
    metadata: (string-utf8 500)
  }
)

(define-map document-versions
  { document-id: uint, version: uint }
  {
    content-hash: (buff 32),
    changes-description: (string-utf8 500),
    created-by: principal,
    created-at: uint,
    previous-version: uint,
    is-amendment: bool
  }
)

(define-map document-access
  { document-id: uint, user: principal }
  {
    access-level: uint,
    granted-by: principal,
    granted-at: uint,
    expires-at: (optional uint)
  }
)

(define-map audit-trail
  { audit-id: uint }
  {
    document-id: uint,
    action: (string-ascii 50),
    actor: principal,
    timestamp: uint,
    details: (string-utf8 500),
    ip-hash: (buff 32)
  }
)

(define-map signature-workflow
  { document-id: uint, order: uint }
  {
    signer: principal,
    is-completed: bool,
    reminder-count: uint,
    last-reminder: (optional uint)
  }
)

(define-map notarization-records
  { document-id: uint }
  {
    notary: principal,
    notarization-date: uint,
    notary-seal-hash: (buff 32),
    jurisdiction: (string-ascii 50),
    certificate-number: (string-ascii 100)
  }
)

;; Public Functions

;; Execute a new document
(define-public (execute-document
  (template-id uint)
  (title (string-utf8 200))
  (content-hash (buff 32))
  (required-signers (list 10 principal))
  (expiration-date (optional uint))
)
  (let
    (
      (document-id (+ (var-get document-nonce) u1))
    )
    (asserts! (> (len title) u0) err-invalid-input)
    (asserts! (> (len required-signers) u0) err-invalid-input)
    
    (map-set documents
      { document-id: document-id }
      {
        creator: tx-sender,
        template-id: template-id,
        title: title,
        content-hash: content-hash,
        status: status-draft,
        required-signers: required-signers,
        created-at: stacks-block-height,
        updated-at: stacks-block-height,
        executed-at: none,
        expiration-date: expiration-date,
        is-notarized: false,
        notary: none,
        current-version: u1
      }
    )
    
    (map-set document-access
      { document-id: document-id, user: tx-sender }
      {
        access-level: access-admin,
        granted-by: tx-sender,
        granted-at: stacks-block-height,
        expires-at: none
      }
    )
    
    (map-set document-versions
      { document-id: document-id, version: u1 }
      {
        content-hash: content-hash,
        changes-description: u"Initial version",
        created-by: tx-sender,
        created-at: stacks-block-height,
        previous-version: u0,
        is-amendment: false
      }
    )
    
    (unwrap-panic (log-audit-event document-id "document-created" u"Document created and initialized" 0x00))
    (var-set document-nonce document-id)
    (ok document-id)
  )
)

;; Add signature to document
(define-public (add-signature
  (document-id uint)
  (signature-hash (buff 64))
  (ip-address-hash (buff 32))
  (metadata (string-utf8 500))
)
  (let
    (
      (document (unwrap! (map-get? documents { document-id: document-id }) err-not-found))
      (sig-record (map-get? signatures { document-id: document-id, signer: tx-sender }))
    )
    (asserts! (is-required-signer tx-sender document-id) err-unauthorized)
    (asserts! (not (is-eq (get status document) status-executed)) err-invalid-status)
    (asserts! (not (has-signed tx-sender document-id)) err-already-signed)
    
    (map-set signatures
      { document-id: document-id, signer: tx-sender }
      {
        signature-hash: signature-hash,
        status: sig-status-signed,
        signed-at: (some stacks-block-height),
        signature-order: u0,
        ip-address-hash: ip-address-hash,
        metadata: metadata
      }
    )
    
    (unwrap-panic (log-audit-event document-id "signature-added" u"Signature added to document" ip-address-hash))
    
    (if (all-signatures-collected document-id)
      (begin
        (map-set documents
          { document-id: document-id }
          (merge document { status: status-executed, executed-at: (some stacks-block-height), updated-at: stacks-block-height })
        )
        (unwrap-panic (log-audit-event document-id "document-executed" u"All signatures collected, document executed" ip-address-hash))
        (ok true)
      )
      (begin
        (map-set documents
          { document-id: document-id }
          (merge document { status: status-pending-signatures, updated-at: stacks-block-height })
        )
        (ok true)
      )
    )
  )
)

;; Create new document version
(define-public (create-version
  (document-id uint)
  (new-content-hash (buff 32))
  (changes-description (string-utf8 500))
  (is-amendment bool)
)
  (let
    (
      (document (unwrap! (map-get? documents { document-id: document-id }) err-not-found))
      (new-version (+ (get current-version document) u1))
    )
    (asserts! (has-write-access tx-sender document-id) err-unauthorized)
    
    (map-set document-versions
      { document-id: document-id, version: new-version }
      {
        content-hash: new-content-hash,
        changes-description: changes-description,
        created-by: tx-sender,
        created-at: stacks-block-height,
        previous-version: (get current-version document),
        is-amendment: is-amendment
      }
    )
    
    (map-set documents
      { document-id: document-id }
      (merge document { current-version: new-version, content-hash: new-content-hash, updated-at: stacks-block-height })
    )
    
    (unwrap-panic (log-audit-event document-id "version-created" changes-description 0x00))
    (ok new-version)
  )
)

;; Grant document access
(define-public (grant-access
  (document-id uint)
  (user principal)
  (access-level uint)
  (expires-at (optional uint))
)
  (let
    (
      (document (unwrap! (map-get? documents { document-id: document-id }) err-not-found))
    )
    (asserts! (has-admin-access tx-sender document-id) err-unauthorized)
    (asserts! (<= access-level access-admin) err-invalid-input)
    
    (map-set document-access
      { document-id: document-id, user: user }
      {
        access-level: access-level,
        granted-by: tx-sender,
        granted-at: stacks-block-height,
        expires-at: expires-at
      }
    )
    
    (unwrap-panic (log-audit-event document-id "access-granted" u"Access granted to user" 0x00))
    (ok true)
  )
)

;; Notarize document
(define-public (notarize-document
  (document-id uint)
  (notary-seal-hash (buff 32))
  (jurisdiction (string-ascii 50))
  (certificate-number (string-ascii 100))
)
  (let
    (
      (document (unwrap! (map-get? documents { document-id: document-id }) err-not-found))
    )
    (asserts! (is-eq (get status document) status-executed) err-not-finalized)
    (asserts! (not (get is-notarized document)) err-already-exists)
    
    (map-set notarization-records
      { document-id: document-id }
      {
        notary: tx-sender,
        notarization-date: stacks-block-height,
        notary-seal-hash: notary-seal-hash,
        jurisdiction: jurisdiction,
        certificate-number: certificate-number
      }
    )
    
    (map-set documents
      { document-id: document-id }
      (merge document { is-notarized: true, notary: (some tx-sender), updated-at: stacks-block-height })
    )
    
    (unwrap-panic (log-audit-event document-id "document-notarized" u"Document notarized" 0x00))
    (ok true)
  )
)

;; Update document status
(define-public (update-document-status (document-id uint) (new-status uint))
  (let
    (
      (document (unwrap! (map-get? documents { document-id: document-id }) err-not-found))
    )
    (asserts! (has-admin-access tx-sender document-id) err-unauthorized)
    (asserts! (is-valid-status new-status) err-invalid-input)
    
    (map-set documents
      { document-id: document-id }
      (merge document { status: new-status, updated-at: stacks-block-height })
    )
    
    (unwrap-panic (log-audit-event document-id "status-updated" u"Document status changed" 0x00))
    (ok true)
  )
)

;; Read-only Functions

(define-read-only (get-document (document-id uint))
  (ok (map-get? documents { document-id: document-id }))
)

(define-read-only (get-signature (document-id uint) (signer principal))
  (ok (map-get? signatures { document-id: document-id, signer: signer }))
)

(define-read-only (get-document-version (document-id uint) (version uint))
  (ok (map-get? document-versions { document-id: document-id, version: version }))
)

(define-read-only (get-audit-event (audit-id uint))
  (ok (map-get? audit-trail { audit-id: audit-id }))
)

(define-read-only (get-document-access (document-id uint) (user principal))
  (ok (map-get? document-access { document-id: document-id, user: user }))
)

(define-read-only (get-notarization (document-id uint))
  (ok (map-get? notarization-records { document-id: document-id }))
)

(define-read-only (get-document-nonce)
  (ok (var-get document-nonce))
)

;; Private Functions

(define-private (is-required-signer (user principal) (document-id uint))
  (match (map-get? documents { document-id: document-id })
    document (is-some (index-of (get required-signers document) user))
    false
  )
)

(define-private (has-signed (user principal) (document-id uint))
  (match (map-get? signatures { document-id: document-id, signer: user })
    sig (is-eq (get status sig) sig-status-signed)
    false
  )
)

(define-private (all-signatures-collected (document-id uint))
  (match (map-get? documents { document-id: document-id })
    document (fold check-signer-status (get required-signers document) true)
    false
  )
)

(define-private (check-signer-status (signer principal) (all-signed bool))
  (and all-signed true)
)

(define-private (has-write-access (user principal) (document-id uint))
  (match (map-get? document-access { document-id: document-id, user: user })
    access (>= (get access-level access) access-write)
    false
  )
)

(define-private (has-admin-access (user principal) (document-id uint))
  (match (map-get? document-access { document-id: document-id, user: user })
    access (is-eq (get access-level access) access-admin)
    false
  )
)

(define-private (is-valid-status (status uint))
  (or
    (is-eq status status-draft)
    (is-eq status status-pending-signatures)
    (is-eq status status-executed)
    (is-eq status status-cancelled)
    (is-eq status status-expired)
  )
)

(define-private (log-audit-event
  (document-id uint)
  (action (string-ascii 50))
  (details (string-utf8 500))
  (ip-hash (buff 32))
)
  (let
    (
      (audit-id (+ (var-get audit-nonce) u1))
    )
    (map-set audit-trail
      { audit-id: audit-id }
      {
        document-id: document-id,
        action: action,
        actor: tx-sender,
        timestamp: stacks-block-height,
        details: details,
        ip-hash: ip-hash
      }
    )
    (var-set audit-nonce audit-id)
    (ok audit-id)
  )
)

;; title: execution-manager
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

