# X++ Global Address Book (DirParty) — Code Review Checklist

Use this checklist for code that creates or modifies parties, customers/vendors' party data,
postal addresses, or contact information.

---

## Data Model

| Table | Role |
|---|---|
| `DirPartyTable` | Party base table (table inheritance; `InstanceRelationType` discriminates) |
| `DirPerson` / `DirOrganization` | Party subtypes |
| `LogisticsLocation` | A location owned by a party, with roles/purposes (Delivery, Invoice, Business, ...) |
| `LogisticsPostalAddress` | The address at a location — **date-effective** (`ValidFrom`/`ValidTo`) |
| `LogisticsElectronicAddress` | Phone, email, URL, fax contact methods |

Key facts to review against:

- `CustTable.Party` / `VendTable.Party` / `HcmWorker.Person` are **RecId FKs into `DirPartyTable`** — a party is shared master data.
- **The GAB is global (cross-company)** — party, location, and address records have no `DataAreaId`. Changing a party's name or address affects every company and every role that references it.
- **A party is not 1:1 with a customer** — the same party can simultaneously be a customer, a vendor, a worker, and a contact. Flag code that assumes deleting/renaming a customer only affects that customer.
- The party's primary address/contacts hang off `DirPartyTable` (`PrimaryAddressLocation`, `PrimaryContactEmail`, `PrimaryContactPhone`, ...) — read primaries from there or the provided views, not by guessing the first location.

---

## Creating and Modifying Parties

### Rules to Enforce

- **Use the `DirParty` framework class** — construct with `DirParty::constructFromCommon(...)` / `DirParty::constructFromPartyRecId(...)` and drive changes through it. Flag direct inserts into `DirPartyTable`/`DirPerson`/`DirOrganization` outside the framework.
- Create the right subtype deliberately (`DirPerson` vs `DirOrganization`) — flag code creating a bare `DirPartyTable`.
- **Person names are date-effective** (`DirPersonName`) — flag in-place updates to a person's name fields; go through the framework so a new effective record is created.
- Party numbers come from the GAB number sequence — flag hand-assigned `PartyNumber` values.
- Customer/vendor creation must create-or-link a party — flag `CustTable.insert()` with an empty `Party` (the framework normally handles this; bypassing it orphans the record).

---

## Addresses and Contact Info

### Rules to Enforce

- **Use the view-based APIs**: populate a `DirPartyPostalAddressView` / `DirPartyContactInfoView` and call `dirParty.createOrUpdatePostalAddress(...)` / `dirParty.createOrUpdateContactInfo(...)` — flag hand-written inserts into `LogisticsLocation`/`LogisticsPostalAddress`/`LogisticsElectronicAddress`. Confirmed signatures on `DirParty` (`Directory` module) **[verified in AOT]**:
  - `public DirPartyPostalAddressView createOrUpdatePostalAddress(DirPartyPostalAddressView _partyPostalAddressView, container _roles = conNull(), ValidTimeStateUpdate _validTimeStateUpdate = ValidTimeStateUpdate::CreateNewTimePeriod)`
  - `public DirPartyContactInfoView createOrUpdateContactInfo(DirPartyContactInfoView _partyContactInfoView, container _roles = conNull(), ValidTimeStateUpdate _validTimeStateUpdate = ValidTimeStateUpdate::CreateNewTimePeriod)`
  - `_roles` defaults to the Business role when left `conNull()`; pass explicit roles to set Delivery/Invoice/etc. `_validTimeStateUpdate` defaults to opening a new effective time period rather than correcting in place.
- **`LogisticsPostalAddress` is date-effective — never update it in place.** An address "change" is a new effective record; the framework handles `ValidFrom`/`ValidTo`. Flag `forUpdate`+`update()` on postal address rows, and flag selects on it without `validTimeState()` when history matters (see `table-patterns.md` Effective Dating).
- Set the **address purpose/role** (Delivery, Invoice, Business) explicitly on the view — flag addresses created without a role; downstream document defaulting depends on it.
- Respect the primary flag — flag code that adds an address and unconditionally marks it primary, silently demoting the existing primary.
- **Transaction documents copy addresses on purpose**: sales/purchase documents reference their own address records (the address at order time). Flag "fixes" that repoint documents at the party's current address — that rewrites history.

---

## Reading Party Data

- Resolve display names via the party: `DirPartyTable::findRec(custTable.Party).Name` (or the table's `name()` helper) — flag joins that reimplement this.
- Look up parties for a customer/vendor through the `Party` FK — flag matching by name strings.
- For queries needing address/contact data, prefer the provided views (`DirPartyPostalAddressView`, `DirPartyContactInfoView`) over hand-built five-table joins.

---

## Key Rules Summary

1. GAB data is **global and shared** — party edits ripple across companies and roles.
2. Framework APIs (`DirParty`, the view-based create-or-update methods) — never raw table writes.
3. Postal addresses and person names are **date-effective** — new effective records, never in-place updates.
4. Always set address purposes; don't blindly reassign the primary.
5. Documents own their address copies — don't repoint them at current party addresses.
