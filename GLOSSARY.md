# Alfie

A native iOS storefront for a fashion retailer, backed by a GraphQL BFF that fronts a commerce
platform (SCAYLE, Shopify or BigCommerce). This glossary fixes the vocabulary for the catalogue, product listing, the
Bag and Wishlist, signing in, and the physical-retail features that reach into them.

## Language

### Catalogue

**Master**:
SCAYLE's grouping of the Products that are one style in different colours (siblings sharing a
`masterKey`). Shopify and BigCommerce have no Master: there a Product already spans every colour.
_Avoid_: parent product, style group

**Product**:
A style offered for sale, independent of size. What a PDP is about. On SCAYLE a Product is also one
colour of a Master; on Shopify and BigCommerce it spans every colour.
_Avoid_: item, article, SKU

**Gallery**:
The ordered photos of a Product (`OmniProduct.images`). What the PDP carousel shows, starting on the
selected Variant's Variant image when it has one.
_Avoid_: variant media, media, images (in prose)

**Variant image**:
The one photo a platform ties to a Variant (`ProductVariant.media`, at most one, usually none).
SCAYLE has none; Shopify falls back to the Product's featured image.
_Avoid_: variant media, variant gallery

**Handle**:
The identifier that addresses a Product in the BFF and in a link. On Shopify it is the platform's
native product handle; on BigCommerce it is a site route path, so it may contain `/`; on SCAYLE it
is the Product's name followed by its numeric id.
_Avoid_: slug, product ID

**Variant**:
A Product in one specific colour and size. The thing a shopper physically picks up and buys.
_Avoid_: option, size, item

**SKU**:
The retailer's identifier for a Variant. The value the app matches on when preselecting which
colour and size a shopper arrives on.

### Physical retail

**Swing tag**:
The card attached to a garment in store, carrying its printed identifiers.

**Barcode**:
The machine-readable number already printed on a Swing tag (as an EAN-13, UPC-A or Code 128 symbol). Issued by the
manufacturer, usually a GTIN's digits, it cannot carry a Handle, so it is looked up exactly as
scanned through the catalogue (SCAYLE only). It usually identifies one Variant; when several Variants share it, it
resolves to the Product alone and no colour or size is preselected.
_Avoid_: EAN, UPC, GTIN (use these only when the specific symbology matters)

**Alfie code**:
A QR code Alfie generates and prints, encoding a link to a Product and the Variant it is attached
to. Distinct from a Barcode: it is ours, it is a QR code, and it needs no catalogue lookup to
interpret.
_Avoid_: QR, product code, scan code, barcode (designs say "Scan Barcode" for the feature; the
thing scanned is still an Alfie code)

### Product listing

**Page request**:
One fetch of one page of a product listing. Exactly three kinds: **Refresh**, **First page**, **Next page**.
_Avoid_: Load more, following page, pagination request

**Refresh**:
A page request for page 1 triggered by pull-to-refresh, usually over loaded products. A refresh over a blocking error that fails stays a blocking error.

**First page**:
A page request for page 1 made when there are no loaded products (screen open, filter or sort applied, retry).

**Next page**:
A page request for the page after the last one loaded, triggered by scrolling to the last product.
_Avoid_: Load more

**Loaded products**:
Real products currently on screen. Skeleton placeholders are not loaded products.
_Avoid_: Grid, products on screen

**No results**:
A first page or refresh that comes back with zero products and no next page. It replaces the product grid with a message and is not an error: the filter bar stays and there is no Retry.
_Avoid_: Empty error, Empty state

### Search

**Search term**:
The text a shopper types to find Products, with surrounding whitespace removed.
_Avoid_: query, keyword, search text

**Search results**:
The product listing a shopper reaches by submitting a Search term.
_Avoid_: results page, SRP

**Recent search**:
A Search term or brand the shopper searched for before, kept on the device and offered while the
Search term is empty.
_Avoid_: search history, recents

**Suggestion**:
A hint offered for a partly typed Search term, before the shopper submits it. Exactly three kinds:
**Keyword suggestion**, **Brand suggestion**, **Product suggestion**. A platform may offer none of a
kind.
_Avoid_: autocomplete, typeahead, hint, search result

**Keyword suggestion**:
A Suggestion that is a fuller Search term. Choosing it shows the Search results for that term.
_Avoid_: term suggestion, query suggestion

**Brand suggestion**:
A Suggestion that is a brand. Choosing it shows that brand's Products.

**Brand listing**:
The Search results a shopper reaches by choosing a Brand suggestion or a brand Recent search: every
Product of that brand, with the brand's name shown where the Search term normally is.
_Avoid_: brand page, brand PLP

**Product suggestion**:
A Suggestion that is one Product. Choosing it opens its PDP.
_Avoid_: product preview

### Failures

**Blocking error**:
A failure shown in place of the content, with a retry. Only raised when there is nothing on screen to keep.
_Avoid_: Error screen, full-screen error

**Transient error**:
A failure shown over content already on screen, which stays. The shopper is told and nothing is replaced.
_Avoid_: Refresh error

**Server error**:
The BFF failed to answer after the app retried. The shopper is told the problem is ours and can try again.

**Rate limited**:
The BFF asked the app to slow down. The shopper is told to wait a moment and try again.

**No connection**:
The device cannot reach the network. The shopper is told to check their connection.
_Avoid_: offline, no internet

**Timeout**:
The BFF did not answer in time. Not a kind of its own for the shopper: it shows the generic failure.

### Bag

**Bag**:
What the shopper sees of their pending purchase, and the name of the tab that shows it.
_Avoid_: basket, cart (in anything shopper-facing)

**Cart**:
The server-side object a Bag renders. It outlives the app process and is owned by the commerce platform.
_Avoid_: bag (for the server object), basket

**Line**:
One Variant with a quantity in a Cart. Re-adding the same Variant raises its quantity instead of adding a second Line.
_Avoid_: item, line item, product

**Bag badge**:
The number on the Bag tab: the summed quantity across the Cart's Lines, absent when the Cart is empty.
_Avoid_: Cart count, line count

**Pending step**:
A quantity the shopper has stepped a Line to and the Cart has not yet confirmed. Only the quantity stepper shows it; the Bag badge and every total show the Cart's.
_Avoid_: optimistic quantity, local quantity

### Wishlist

**Wishlist**:
The Variants a shopper has saved to come back to, kept on the device. It needs no sign-in.
_Avoid_: favourites, saved items, likes

### Customers

**Shopper**:
Anyone using the app, signed in or not.
_Avoid_: user, visitor

**Customer**:
A shopper's account at the commerce platform: what a shopper signs in to.
_Avoid_: account, member, user

**Sign in**:
The shopper proving on this device that they are a Customer, so the app acts for that Customer.
_Avoid_: log in, login (except when naming BFF operations)

**Sign out**:
The shopper ending their sign-in on this device, so the app no longer acts for a Customer.
_Avoid_: log out, logout (except when naming BFF operations)

**Signed in**:
The app is acting for a Customer.
_Avoid_: logged in, authenticated

**Signed out**:
The app is acting for a shopper with no Customer.
_Avoid_: logged out, anonymous

**Sign-in expiry**:
A Customer's sign-in ending without the shopper signing out, because the platform or the BFF ended it.
_Avoid_: session timeout, forced logout, kicked out

**Sign-in method**:
How the platform lets a shopper sign in: Password sign-in or Hosted sign-in. The platform decides, not the shopper.
_Avoid_: login type, auth flow, login flow

**Password sign-in**:
Signing in by typing an email and password into our own screen.
_Avoid_: native login, credentials login

**Hosted sign-in**:
Signing in on the platform's own page, opened in an in-app browser, which hands the shopper back when done.
_Avoid_: web login, OAuth login, SSO

### BFF access

**BFF API key**:
The opaque token the app presents to the BFF to be let in. It identifies the calling app, not a shopper, and is the same whichever commerce platform the BFF fronts.
_Avoid_: Bearer credential, auth token, platform token

### App lifetime

**App composition**:
The services and view models built together when the app launches. There is one per app process and it lives until the process ends.
_Avoid_: app session, reboot, soft restart

### Design tokens

**Primitive token**:
A raw design value with no intent attached: a palette colour or a step on the spacing scale. Semantic tokens are built from it.
_Avoid_: raw palette, palette colour, base token

**Semantic token**:
A design value named for the role it plays, such as a primary button's background or extra-small spacing. What a screen or component styles itself with.
_Avoid_: theme colour, alias token
