import Foundation

/// Combines authoritative quota sources (statusline / app-server) with full local token ledgers
/// so quota windows and daily/multi-day token totals never cancel each other out.
public enum SnapshotFusionService {
    public static func fuseClaude(statusline: ProviderSnapshot, localJSONL: ProviderSnapshot?) -> ProviderSnapshot {
        guard let localJSONL else { return statusline }

        var fused = statusline
        if !localJSONL.events.isEmpty {
            fused.events = localJSONL.events
            fused.todayTokens = localJSONL.todayTokens > 0
                ? max(localJSONL.todayTokens, statusline.todayTokens)
                : statusline.todayTokens
            fused.todayCacheReadTokens = localJSONL.todayCacheReadTokens > 0
                ? localJSONL.todayCacheReadTokens
                : statusline.todayCacheReadTokens
            if let localCost = localJSONL.todayCostUSD, localCost > 0 {
                if let statusCost = statusline.todayCostUSD {
                    fused.todayCostUSD = max(localCost, statusCost)
                } else {
                    fused.todayCostUSD = localCost
                }
            }
        }

        if fused.model?.isEmpty != false {
            fused.model = localJSONL.model
        }
        fused.updatedAt = max(statusline.updatedAt, localJSONL.updatedAt)

        if !localJSONL.isStale || !statusline.isStale {
            fused.isStale = false
            fused.confidence = .high
            fused.statusMessage = "Connected"
        }
        return fused
    }

    public static func fuseCodex(web: ProviderSnapshot, local: ProviderSnapshot?) -> ProviderSnapshot {
        guard let local else { return web }

        let webHasQuota = web.fiveHour != nil || web.weekly != nil || web.monthly != nil
        let localHasData = !local.events.isEmpty || local.fiveHour != nil || local.weekly != nil || local.todayTokens > 0

        if webHasQuota {
            var fused = web
            if !local.events.isEmpty {
                fused.events = local.events
                fused.todayTokens = local.todayTokens
                fused.todayCacheReadTokens = local.todayCacheReadTokens
                fused.todayCostUSD = local.todayCostUSD ?? web.todayCostUSD
            }
            if fused.model?.isEmpty != false {
                fused.model = local.model
            }
            fused.updatedAt = max(web.updatedAt, local.updatedAt)
            return fused
        }

        if localHasData {
            return local
        }

        return web
    }
}
