## Description

This PR introduces the core smart contract infrastructure for the Legal Document Automation Platform, implementing two essential contracts that enable decentralized legal document management on the Stacks blockchain.

## Contracts Added

### template-generator.clar (322 lines)

A comprehensive contract for managing legal document templates with jurisdiction-specific customization capabilities:

**Key Features:**
- Create and manage document templates for 5 document types (rental, employment, NDA, operating agreements, wills)
- Jurisdiction-specific requirements and customizations
- Clause management with plain language explanations
- Template validation and status management
- User access control and permissions
- Template customization for individual users

**Public Functions:**
- `create-template`: Initialize new document templates
- `add-clause`: Add optional or required clauses
- `customize-template`: User-specific template modifications
- `validate-template`: Verify template completeness
- `update-template-status`: Manage template lifecycle
- `set-jurisdiction-requirements`: Define jurisdiction rules
- `grant-template-access`: Share templates with users

### execution-manager.clar (464 lines)

Handles document execution, signature collection, and comprehensive audit trails:

**Key Features:**
- Document execution workflow management
- Multi-party e-signature collection
- Document version control and amendments
- Complete audit trail for all actions
- Access control with granular permissions
- Remote notarization support
- Signature workflow with automatic status updates

**Public Functions:**
- `execute-document`: Create new document from template
- `add-signature`: Collect signatures from parties
- `create-version`: Track document amendments
- `grant-access`: Share document access
- `notarize-document`: Add notarization records
- `update-document-status`: Manage document lifecycle

## Technical Implementation

Both contracts feature:
- **Data Integrity**: Comprehensive error handling and validation
- **Security**: Role-based access controls and permission checks
- **Transparency**: Full audit trails with immutable records
- **Scalability**: Efficient data structures using maps and nonces
- **Compliance**: Jurisdiction-aware document requirements

## Testing

All contracts pass Clarinet validation:
```
✔ 2 contracts checked
```

## Use Cases

1. **Rental Agreements**: Generate lease contracts with state-specific clauses
2. **Employment Contracts**: Create compliant employment agreements
3. **NDAs**: Quick non-disclosure agreement execution
4. **Wills**: Secure, notarized will creation
5. **Business Formation**: Operating agreements for entities

## Benefits

- **Decentralized**: No central authority controlling documents
- **Transparent**: All actions recorded on-chain
- **Secure**: Cryptographic signatures and access controls
- **Cost-Effective**: Reduced legal fees for common documents
- **Accessible**: Easy-to-use templates with plain language

## Future Enhancements

- Integration with major e-signature providers
- AI-powered clause recommendations
- Multi-language support
- Mobile application
- Attorney marketplace connection
