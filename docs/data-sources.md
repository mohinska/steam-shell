# Data sources

| What | From | Key | Documented |
|---|---|---|---|
| Library, hours, profile | `api.steampowered.com`: GetOwnedGames, GetPlayerSummaries | yes | yes |
| Achievements | `api.steampowered.com`: GetPlayerAchievements, GetSchemaForGame, GetGlobalAchievementPercentagesForApp | yes | yes |
| Store search and pages, systems and requirements | `store.steampowered.com/api`: storesearch, appdetails | no | **no** |
| Prices and covers of many games, links to YouTube, Discord and others | `api.steampowered.com`: IStoreBrowseService/GetItems | no | **no** |
| Wishlist, public | `api.steampowered.com`: IWishlistService/GetWishlist | no | **no** |
| Wishlist, private, and changing it | `store.steampowered.com`: dynamicstore/userdata (the followed studios too, their names come from `steamcommunity.com/gid`), api/addtowishlist, api/removefromwishlist | sign-in | **no** |
| Similar games, for Discover and the pages of games | `store.steampowered.com/recommended/morelike`, a page for people; only the numbers of the games are read | no | **no** |
| Developers and publishers | `store.steampowered.com`: the page of the studio, for people (description, picture and links are read), and the search by studio | no | **no** |
| Reviews and rating | `api.steampowered.com`: IUserReviewsService/GetAppReviews | no | yes |
| Pictures | Steam's picture servers | no | no |
| Games without Steam: name, icon, genre, version, last use | the apps in `/Applications` and `~/Applications`, read only | no | yes |
| Description, photos, rating of games from the App Store | `itunes.apple.com/lookup`, asked by the id of the game when its page is opened | no | partly |
| Account name, installed games | files of Steam on this Mac, read only | no | no |

Everything is free. Nothing is sent anywhere but to Steam, and to Apple the ids of games that came from the App Store.

- **Game Center.** Apple gives an app only its own Game Center data, so achievements and hours of other games cannot be read.
- **Limits.** The Web API allows 100,000 requests a day. The store has no published limit; people report about 200 requests in 5 minutes, so the search waits for a pause in typing.
- **The store may break.** Its addresses are not documented and can change without notice. The library does not depend on them.
- **Private profiles.** With "Game details" not public, Steam may refuse achievements even to the owner's key.
- **Key.** Only in `~/Library/Application Support/SteamShell/web-api-key`, a file that other users of the Mac cannot read; it is left out of backups. Errors never contain the address of a request, because the key is part of it.
