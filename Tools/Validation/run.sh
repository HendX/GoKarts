#!/bin/bash
# Run in project root after swift test -c release, so @testable is available.
set -eu
case "$1" in MigrateTracks|TrackStudio|BrowserReview|PitReview|StageReview|BrandReview|PresentationReview|VenueReview|DisplayReview|DecalReview|ControllerReview|IndoorRivals|IndoorSteering|LightReview|WallReview|GridReview|HeroReview|StudioReview|ImpactReview|RunoffReview|ConsumerReview|MobileReview|CanberraTiming|CanberraLap|RentalPlans|AdelaideReview|DistrictReview|StickReview|SteeringReview|AccessReview|Audio|PassBy|Starts|Traffic|RaceCost|Profile|Cadence|SteeringCadence|Transfer|Rentals|Contacts|Sprint|CornerExit|SprintAudit|ContactView|LoadTrace|IndoorGeometry|FramePacing|MenuReview|FleetReview|RigControl|Rim|PoseReview|SiteReview|MonartoReview|CircuitReview|CornerReview) ;; *) exit 2 ;; esac
extra=()
if [[ $1 == CircuitReview || $1 == MigrateTracks ]]; then extra=(Tools/Validation/{VenueManifest,TrackBaseline}.swift); fi
if [[ $1 == MigrateTracks ]]; then extra+=(Tools/Validation/{InfrastructureReview,TrackMaterials}.swift); fi
case "$1" in PitReview|ControllerReview|VenueReview|IndoorRivals|PresentationReview|Traffic|RaceCost|MobileReview|MenuReview|FleetReview|CornerReview) extra=(Tools/Validation/ReviewPilot.swift) ;; esac
if [[ $1 == TrackStudio || $1 == PitReview || $1 == DisplayReview || $1 == DecalReview ]]; then extra+=(Tools/Validation/VenueManifest.swift); fi
if [[ $1 == TrackStudio ]]; then extra+=(Tools/Validation/{FilletEditor,TrackKit}.swift); fi
swiftc -O -Xfrontend -disable-sandbox -Xcc -fmodule-map-file=.build/release/Optics.build/module.modulemap -lc++ -I .build/release/Modules -module-cache-path .build/cache -parse-as-library "Tools/Validation/$1.swift" ${extra[@]+"${extra[@]}"} @.build/release/Apex.product/Objects.LinkFileList -o ".build/check-$1"
".build/check-$1" "${@:2}"
