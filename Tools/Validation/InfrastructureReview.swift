// Extraction only. Never register a venue in the document compiler.
import Foundation
@testable import RacingCore
@testable import Apex

extension CircuitID {
    func extractSite() throws -> TrackDocument.Site {
        let t = referenceCircuit(false)
        let ground = t.terrain ?? t.venueTerrain
        guard isGP || ground != nil || t.venue.isIndoor || t.hasRentalYard || localGrounds || openGrounds != nil else { throw TrackDocument.Issue("Missing terrain for \(name)") }
        var scenery = TrackDocument.Scenery()
        if isGP {
            scenery.grounds = .init(banner:t.isStreetCircuit ? "ADELAIDE" : "GULF COAST",
                                    turf:t.isStreetCircuit ? 0x8b9367 : 0x98986c,palms:false,timingBoard:false,reverseApex:0)
        } else if localGrounds {
            let world = t.worldCircuit
            var grounds = TrackDocument.Grounds(banner:world?.sign ?? (t.venue == .saltpan ? "SALTPAN" : "EMU KARTS"),
                                               turf:t.venue == .outdoor ? 0x799950 : 0x9b985e,palms:false,timingBoard:true,reverseApex:0)
            if let palette = VenueScenery(t), let world {
                func rgbCode(_ p: P) -> Int {
                    let v = (p*Float(255)).rounded(.toNearestOrAwayFromZero)
                    return Int(v.x)<<16 | Int(v.y)<<8 | Int(v.z)
                }
                grounds = .init(banner:world.sign,turf:palette.turf,palms:false,timingBoard:world.kart != .two,reverseApex:0)
                grounds.edging = [palette.shoulder,palette.kerbA,palette.kerbB,palette.barrierA,palette.barrierB].map(rgbCode)
                if let hall = RentalHall(t) {
                    grounds.enclosure = .init(bounds:Q(hall.rear,hall.front,hall.low,hall.high),height:hall.height,
                                              doors:hall.doors.map { V($0.lowerBound,$0.upperBound) })
                } else if world == .mallala { grounds.tieIns = V(42,428) }
                else {
                    let routes = Self.migrationInventory.filter { $0.siteID == siteID }
                    let origins = Dictionary(uniqueKeysWithValues:routes.map {
                        ($0.layoutID,$0 == .world(.xkartsJunior) ? V(126,0) : V.zero)
                    })
                    for route in routes {
                        if let label = route.referenceCircuit(false).worldCircuit?.sign, label != grounds.banner {
                            var labels = grounds.layoutBanners ?? [:]
                            labels[route.layoutID] = label
                            grounds.layoutBanners = labels
                        }
                    }
                    grounds.paddock = .reference(shared:world.southern,origins:origins)
                }
            }
            if world == nil, t.venue == .outdoor { grounds.mountains = true }
            if t.venue == .saltpan { grounds.windmillTurn = 7 }
            scenery.grounds = grounds
        } else if rentalFeatures && !t.usesDeck {
            scenery.warehouse = .init(graphic:t.featureGraphic,pattern:t.stagingStation != nil ? 1 : IndoorVenue.Style(t).seed % 3,
                closed:true,darkRail:t.stagingStation == nil,serviceBay:false,depth:t.flatRailDepth,
                stagingStation:t.stagingStation,offsetTurn:t.offsetTurn,bowl:t.camberedIsland)
        } else if hasFitout {
            scenery.warehouse = .init(graphic:t.featureGraphic,pattern:IndoorVenue.Style(t).seed % 3,
                closed:false,darkRail:false,serviceBay:!t.hasOvalSeating,depth:t.flatRailDepth,
                fitout:t.hasOvalSeating ? .grandstand : .linked)
        } else if let w = openGrounds {
            let palette = VenueScenery(t)
            scenery.grounds = .init(banner:w.sign,turf:palette?.turf ?? (w == .kranji ? 0x59784b : w == .algarve ? 0xb79a62 : 0x9b985e),
                palms:w == .kranji,timingBoard:w.kart != .two,reverseApex:w == .killarney ? -0.4 : 0,garage:palette?.garage)
        } else if let w = warehouse {
            let pattern: Int
            switch w {
            case .bayswater,.kingston: pattern = 0
            case .thomastown: pattern = 1
            case .moorePark,.mooreInfield,.mooreSprint,.oxley: pattern = 2
            default: pattern = IndoorVenue.Style(t).seed % 3
            }
            scenery.warehouse = .init(graphic:t.featureGraphic,pattern:pattern,closed:t.closedWarehouse,
                darkRail:w == .canary,serviceBay:!t.closedWarehouse && w != .dubai,depth:t.flatRailDepth)
        } else if isComplex {
            scenery.complex = t.rentalComplex
        } else if t.hasSprintPark {
            scenery.park = .reference
            scenery.district = District.park
        } else if t.hasRentalYard {
            scenery.yard = .reference
        } else if isMonarto {
            scenery.tower = .reference
            scenery.district = District.monarto
            let reference = TrackDocument.Paddock.reference
            let closures = Dictionary(uniqueKeysWithValues:Venue.monarto.kartLayouts.map { layout in
                (CircuitID.layout(layout).layoutID,layout.coneRows.map { Q($0.0.x,$0.0.y,$0.1.x,$0.1.y) })
            })
            scenery.paddock = .init(pads:reference.pads,control:reference.control,sheds:reference.sheds,
                                    service:reference.service,closures:closures)
        } else if self == .world(.portElliot) {
            guard let town = District.town, let field = District.data, let plan = t.siteFrame else {
                throw TrackDocument.Issue("Missing coastal district assets")
            }
            scenery.frontage = .reference
            scenery.district = District.port
            scenery.neighbourhood = .init(town:town,north:field.north,roads:PortElliotSurvey.roads,
                buildings:PortElliotSurvey.buildings,shop:PortElliotSurvey.shopID,yard:PortElliotSurvey.tradeYard,
                shed:PortElliotSurvey.shed,poles:PortElliot.lightPoles,guardRadius:PortElliot.poleGuardRadius,
                parked:PortElliot.stagedKarts(in:CircuitPitLane(t),site:plan))
        } else if t.deckRoute != nil {
            var deck = TrackDocument.Deck.standard
            if t.venue != .stratford {
                if t.venue != .wandsworth { deck.fascia = t.hasCompactDeck ? 0xcbea38 : 0xe13943 }
                deck.wideFascia = deck.fascia
            }
            if let span = t.underpass {
                deck.underpass = span
                deck.fascia = 0xd5eb38
                deck.wideFascia = deck.fascia
            }
            scenery.deck = deck
        } else {
            scenery.blocks = .reference
            scenery.charging = t.chargingIsland
        }
        var hall: TrackDocument.Hall?
        if t.venue.isIndoor {
            let style = IndoorVenue.Style(t), rails = t.railPalette
            func colour(_ c: P) -> Int {
                let bytes = c * Float(255)
                return Int(bytes.x.rounded())<<16 | Int(bytes.y.rounded())<<8 | Int(bytes.z.rounded())
            }
            let island = scenery.charging != nil
            hall = .init(label:style.name,paint:colour(style.paint),accent:colour(style.accent),
                         wall:colour(style.wall),steelwork:colour(style.steelwork),seed:style.seed,
                         prints:(0..<(island ? 7 : 8)).map(t.wallPrint),mural:island ? 5 : nil,
                         rails:[rails.0,rails.1,rails.2,rails.3],baffles:t.venue == .stratford)
        }
        scenery.finish = .init(road:t.stagingStation != nil ? 0xa09c93 : t.camberedIsland != nil ? 0x48474a : t.offsetTurn != nil ? 0x444658 :
                              t.hasOvalSeating ? 0x85817e : warehouse != nil || hasFitout ? 0x444658 : t.hasChargingHall ? 0xa49f96 : t.usesDeck ? ([.wandsworth,.stratford].contains(t.venue) ? 0x44444c : 0x515156) :
                              t.hasCoastalSurvey ? 0x696967 : 0x595c64,hall:hall)
        return .init(ground:ground,roads:t.venueRoads,serviceRoad:t.kartLayout?.pitRoad ?? [],scenery:scenery)
    }

    func sessionRules(_ track: Circuit,_ other: Circuit?) -> TrackDocument.SessionRules {
        var drive = track.rentalDrive ?? .standard
        if track.camberedIsland != nil {
            drive = .init(limit:track.speedLimit(.four),mass:track.referenceMass(.four),watts:6.5*745.7,torque:13.2)
        } else if track.hasOvalSeating {
            drive = .init(limit:track.speedLimit(.four),mass:163.3,watts:4900,torque:13.5)
        } else if (localGrounds || openGrounds != nil) && recommended == .four {
            drive = .init(limit:track.speedLimit(.four),mass:drive.mass,watts:drive.watts,torque:drive.torque,
                          gearing:openGrounds == .kranji ? Vehicle.four.topSpeed : nil,
                          powerGearing:track.hasEnclosure ? Vehicle.four.topSpeed : nil)
        }
        return .init(vehicle:recommended,pitStart:track.hasPitStart,reversePitStart:other?.hasPitStart ?? false,
              interval:QualifyingPits.releaseInterval,minimumGrace:QualifyingPits.minimumGrace,
              graceLaps:QualifyingPits.graceLaps,missedPlaces:QualifyingPits.penalty,proPreview:track.proPreview,
              cornerReserve:track.rivalReserve,electricLimit:track.speedLimit(.electric),
              petrol:recommended == .four ? drive : nil,coaching:track.coaching(.electric))
    }

    func infrastructure(_ t: Circuit,_ other: Circuit?) -> TrackDocument.Infrastructure {
        func faces(_ track: Circuit) -> [UInt8] {
            let mask: [UInt8] = track.road.indices.map { i in
                (track.hasBarrier(index:i,side:1) ? 1 : 0) | (track.hasBarrier(index:i,side:-1) ? 2 : 0)
            }
            return mask.allSatisfy { $0 == 3 } ? [] : mask
        }
        func frame(_ track: Circuit) -> TrackDocument.Frame {
            var anchor = V.zero, east = V(1,0), scale: Float = 1
            if localGrounds || openGrounds != nil { anchor = track.mapCenter }
            else if let plan = track.siteFrame, warehouse == nil {
                if track.hasSprintPark {
                    anchor = track.mapCenter
                } else if track.rentalComplex != nil {
                    // Two-stage registration lives in the common site drawing.
                } else if track.hasRentalYard {
                    // Flat yard, no terrain registration.
                } else if isMonarto {
                    scale = Circuit(kartLayout:.monartoA).siteFrame!.scale/plan.scale * (track.anticlockwise ? -1 : 1)
                    east = V(-0.045,-0.999)
                } else {
                    anchor = plan.point(PortElliotSurvey.shedAnchor)
                    east = -left(plan.mapUp)
                }
            }
            let lane = track.splitAccess != nil ? nil : Lap(track,recommended).pitLane
            return .init(center:track.mapCenter,span:track.mapSpan,scale:track.geographicScale,plan:track.siteFrame,
                         terrainOrigin:anchor,east:east,terrainScale:scale,overpasses:track.overpasses,
                         kerbs:track.mappedKerbs,faces:faces(track),grid:(0..<(isGP ? 18 : 10)).map(track.gridBox),
                         pit:lane.map { $0.definition(obstacles:track.pitObstacles($0)) })
        }
        var fixtures: TrackDocument.HallFixtures?
        if t.venue.isIndoor {
            let building = IndoorVenue(Lap(t,recommended),mesh:Mesh())
            fixtures = .init(center:building.center,span:building.span,height:building.height,
                                     lightGrid:building.grid.grid,lights:building.grid.fixtures,
                                     thirdLevel:t.thirdLevel,slopedBaffles:t.venue == .wandsworth,
                                     coveredApproach:t.coveredApproach,displayStation:t.hasChargingHall ? 12 : 0,
                                     displayClearance:2,displayAim:0.65)
        }
        var markings: TrackDocument.RouteMarkings?
        if isComplex, let layout = t.kartLayout {
            markings = .init(tint:t.mapTint,closures:layout.coneRows.map { Q($0.0.x,$0.0.y,$0.1.x,$0.1.y) })
        }
        return .init(kerbWidth:t.kerbWidth,rippleLift:t.rippleProfile.lift,wallOffset:t.wallOffset,
                     forward:frame(t),rotated:other.flatMap { $0.anticlockwise ? frame($0) : nil },
                     reverseGrid:other.map { (0..<10).map($0.gridBox) } ?? [],reverseFaces:other.map(faces) ?? [],
                     route:markings,split:t.splitAccess,compact:t.compactDeck,fixtures:fixtures,formula:t.formulaFacilities)
    }
}

/// Probe between samples and beyond both road edges. Comparing only stations
/// misses branch cuts, terrain transforms and interpolation discrepancies.
func checkInfrastructure(_ a: Lap,_ b: Lap) throws {
    let x = a.track, y = b.track
    guard y.grandPrix == nil, x.formulaFacilities == y.formulaFacilities, y.deckRoute == nil, y.worldCircuit == nil, y.kartLayout == nil,
          (0..<(x.isFormulaCircuit ? 18 : 10)).allSatisfy({ x.gridBox($0) == y.gridBox($0) }),
          y.sessionRules != nil, a.vehicle == b.vehicle, x.speedLimit(a.vehicle) == y.speedLimit(b.vehicle),
          (0...40).allSatisfy({ x.power(a.vehicle,at:Float($0)/2) == y.power(b.vehicle,at:Float($0)/2) }),
          (0...40).allSatisfy({ x.kartRPM(a.vehicle,speed:Float($0)/2,throttle:0.6) == y.kartRPM(b.vehicle,speed:Float($0)/2,throttle:0.6) }),
          x.hasPitStart == y.hasPitStart, x.proPreview == y.proPreview, x.rivalReserve == y.rivalReserve,
          x.coaching(a.vehicle) == y.coaching(b.vehicle), x.speedLimit(.electric) == y.speedLimit(.electric),
          y.installation != nil, x.compactDeck == y.compactDeck, x.splitAccess == y.splitAccess, x.tyreChains == y.tyreChains,
          (a.pitLane != nil) == (b.pitLane != nil),
          x.rentalComplex == y.rentalComplex, x.mapTint == y.mapTint, (x.serviceLane ?? []) == (y.serviceLane ?? []),
          x.terrain == y.terrain, x.venueTerrain == y.venueTerrain,
          x.camberedIsland == y.camberedIsland, x.offsetTurn == y.offsetTurn, x.stagingStation == y.stagingStation,
          x.underpass == y.underpass, x.hasEnclosure == y.hasEnclosure, x.dryOnly == y.dryOnly,
          x.siteFrame == y.siteFrame, x.overpasses == y.overpasses,
          x.mappedKerbs == y.mappedKerbs, x.monartoCells == y.monartoCells,
          x.venueRoads == y.venueRoads, (a.pitLane.map({ x.pitObstacles($0) }) ?? []) == (y.installation?.frame.pit?.obstacles ?? []) else {
        throw TrackDocument.Issue("Site or pit obstacles")
    }
    for i in x.road.indices {
        let s = x.station(i)+x.step*0.371
        let section = x.section(s)
        guard x.width(at:s) == y.width(at:s) else { throw TrackDocument.Issue("Width at \(s)") }
        for side: Float in [-1,1] {
            let p = section.across(side*(x.width(at:s)/2+0.08))
            let start = x.barrierPoint(index:i,side:side), end = x.barrierPoint(index:i+1,side:side)
            guard x.height(at:p,station:s) == y.height(at:p,station:s),
                  x.gradient(at:p,station:s) == y.gradient(at:p,station:s),
                  x.hasKerb(at:s,side:side) == y.hasKerb(at:s,side:side),
                  x.hasBarrier(index:i,side:side) == y.hasBarrier(index:i,side:side),
                  x.barrierOffset(at:s,side:side) == y.barrierOffset(at:s,side:side),
                  a.pitLane?.opensFace(start,end,track:x,station:s) == b.pitLane?.opensFace(start,end,track:y,station:s),
                  !x.hasChargingHall || x.usesBlock(section.point,side:side) == y.usesBlock(section.point,side:side)
            else { throw TrackDocument.Issue("Edge at \(s), side \(side)") }
        }
    }
    guard let lane = a.pitLane, let copy = b.pitLane else {
        guard x.isFormulaCircuit || x.hasCompactDeck || x.closedWarehouse || x.offsetTurn != nil || x.stagingStation != nil || x.camberedIsland != nil || x.underpass != nil, b.pitLane == nil, QualifyingPits(a) == nil, QualifyingPits(b) == nil else {
            throw TrackDocument.Issue("Unexpected missing lane")
        }
        return
    }
    guard lane.branches == copy.branches, lane.halfWidth == copy.halfWidth, lane.rails == copy.rails
    else { throw TrackDocument.Issue("Branch tangent, width or rail drift") }
    // Sample within each branch only. A fictitious edge across the transfer
    // gap would give false pavement and incorrect longitudinal stations.
    for p in lane.branches.joined() {
        for offset in [-lane.halfWidth,0,lane.halfWidth] {
            let point = p.across(offset)
            guard lane.contains(point) == copy.contains(point), lane.nearMouth(point) == copy.nearMouth(point),
                  lane.speedZone(at:point) == copy.speedZone(at:point),
                  lane.gridStation(point,track:x) == copy.gridStation(point,track:y)
            else { throw TrackDocument.Issue("Pit at \(point)") }
        }
    }
    switch (QualifyingPits(a),QualifyingPits(b)) {
    case (.some(let old),.some(let new)):
        guard old.grace == new.grace, old.interval == new.interval, old.missedReturnPlaces == new.missedReturnPlaces,
              old.entry == new.entry, old.exit == new.exit, old.instruction == new.instruction,
              (0..<8).map(old.slot) == (0..<8).map(new.slot) else { throw TrackDocument.Issue("Pit queue") }
    case (.none,.none): break
    default: throw TrackDocument.Issue("Pit eligibility")
    }
}
