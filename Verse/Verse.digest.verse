<#
Copyright Epic Games, Inc. All Rights Reserved.
#################################################
Generated Digest of Verse API
DO NOT modify this manually!
Generated from build: ++Fortnite+Release-44.00-CL-61384392
#################################################
#>

# Verse path: /Verse.org
using {/Verse.org/Native}
@available {MinUploadedAtFNVersion := 4300}
# Module import path: /Verse.org/Progression
Progression<public> := module:
    using {/Verse.org/Simulation}
    using {/Verse.org/AgentGroup}
    # Describes how a participant relates to a quest.
    quest_participant_info<native><public> := class<castable>(member_info_interface):
        # Sets `Contribute`, enrolling or withdrawing this participant's contribution on the quest that holds this info.
        SetContribute<final><native><public>(InContribute:logic)<transacts>:void

        # Sets `Observe`, enrolling or withdrawing this participant as an observer of the quest that holds this info.
        SetObserve<final><native><public>(InObserve:logic)<transacts>:void

        # Sets `Receive`, enrolling or withdrawing this participant as a reward recipient of the quest that holds this info.
        SetReceive<final><public>(InReceive:logic)<transacts>:void = external {}

        # Whether this participant may make progress on the quest; `true` by default.
        # Write it with `SetContribute`.
        var<private> Contribute<native><public>:logic = external {}

        # Whether this participant may observe quest state; `true` by default.
        # Write it with `SetObserve`.
        var<private> Observe<native><public>:logic = external {}

        # Whether this participant may receive rewards; `true` by default.
        # Write it with `SetReceive`.
        var<private> Receive<native><public>:logic = external {}

    # Record binding a quest to a participant with participation info.
    quest_membership<native><public> := class<final><epic_internal>:
        # The quest this membership belongs to.
        Quest<native><public>:quest

        # The participant in this membership.
        Participant<native><public>:quest_participant

        # This membership's live participation info.
        Info<native><public>:quest_participant_info

    # Returned when a quest membership call cannot be honored.
    quest_error<native><public> := class<abstract><computes><castable>:

    # A completable goal with dynamic participation and terminal completion state. Participants join and abandon over time, each with its own `Contribute`, `Observe` and `Receive` info, and the quest completes once.
    #   * A mission system where every player in the game works toward one shared goal.
    #   * A tutorial quest line that guides a player through the mechanics of your game, one quest after another.
    #   * An achievement system where each player owns a quest and progresses toward it alone.
    quest<native><public> := class<abstract>(objective):
        # Adds `Participant` with `Info` to this quest and returns the new membership; a refusal returns an error, and a `CanJoin` veto returns that guard's own errors.
        (/Verse.org/Progression/quest:)Join<native><final><public>(Participant:quest_participant, Info:quest_participant_info)<transacts>:result(quest_membership, []quest_error)

        # Removes `Participant` from this quest; a refusal returns an error, and a `CanAbandon` veto returns that guard's own errors.
        Abandon<native><final><public>(Participant:quest_participant)<transacts>:result(void, []quest_error)

        # Moves this quest and its memberships into `InCollection`; no `JoinEvent` or `AbandonEvent` fires.
        SetCollection<native><final><public>(InCollection:quest_collection)<transacts>:void

        # Succeeds if `Participant` may join this quest under `Info`; the default succeeds.
        # Veto by returning errors.
        CanJoin<native><native_callable><public>(Participant:quest_participant, Info:quest_participant_info)<reads>:result(void, []quest_error)

        # Succeeds if `Participant` may abandon this quest; `Info` is the participation the dropped membership held, and the default succeeds.
        # Veto by returning errors.
        CanAbandon<native><native_callable><public>(Participant:quest_participant, Info:quest_participant_info)<reads>:result(void, []quest_error)

        # Called when a participant joins this quest.
        OnJoin<native><native_callable><protected>(Participant:quest_participant, Info:quest_participant_info)<transacts>:void

        # Called when a participant abandons this quest.
        OnAbandon<native><native_callable><protected>(Participant:quest_participant, Info:quest_participant_info)<transacts>:void

        # Called when this quest completes.
        OnComplete<override><native><native_callable>(Reason:complete_objective_reason)<transacts>:void

        # The collection this quest belongs to; an archetype must name one.
        # Write it with `SetCollection`.
        var<private> Collection<native><public>:quest_collection

        # Signaled when a participant joins this quest; sends the new `quest_membership`.
        JoinEvent<native><final><public>:listenable(quest_membership) = external {}

        # Signaled when a participant abandons this quest; sends the removed `quest_membership`.
        AbandonEvent<native><final><public>:listenable(quest_membership) = external {}

    # Delivered by `quest_collection.CompleteEvent`.
    quest_complete_event_data<native><public> := struct<epic_internal>:
        # The quest that completed.
        Quest<native><public>:quest

        # Why it completed.
        Reason<native><public>:complete_objective_reason

    # The source of truth for quest participation. Home quests in one collection per scope: per player, per team or shared by the whole session.
    #   * Per player: each player's own quest log and achievements.
    #   * Per team: a team's missions, joined by a team participant.
    #   * Shared: one collection every participant joins for a server-wide goal.
    quest_collection<native><public> := class<unique>:
        # Called when a participant joins a quest in this collection.
        # Not called when `SetCollection` moves a quest in.
        OnJoin<native><native_callable><protected>(Membership:quest_membership)<transacts>:void

        # Called when a participant abandons a quest in this collection.
        # Not called when `SetCollection` moves a quest out.
        OnAbandon<native><native_callable><protected>(Membership:quest_membership)<transacts>:void

        # Called once when a quest in this collection completes.
        OnComplete<native><native_callable><protected>(Quest:quest, Reason:complete_objective_reason)<transacts>:void

        # Signaled when a participant joins any quest in this collection; sends the new `quest_membership`.
        JoinEvent<native><final><public>:listenable(quest_membership) = external {}

        # Signaled when a participant abandons any quest in this collection; sends the removed `quest_membership`.
        AbandonEvent<native><final><public>:listenable(quest_membership) = external {}

        # Signaled once when a quest in this collection completes.
        CompleteEvent<native><final><public>:listenable(quest_complete_event_data) = external {}

        # All memberships indexed by quest.
        var<private> Quests<native><public>:[quest][]quest_membership = external {}

        # All memberships indexed by participant.
        var<private> Participants<native><public>:[quest_participant][]quest_membership = external {}

    # Delivered by `quest_participant.CompleteEvent`.
    quest_membership_complete_event_data<native><public> := struct<epic_internal>:
        # This participant's membership in the quest that completed.
        Membership<native><public>:quest_membership

        # Why the quest completed.
        Reason<native><public>:complete_objective_reason

    # An identity that joins quests and holds memberships. `agent_quest_participant` is a single agent; subclass `quest_participant` for any other identity, such as a team, and enroll its agents from `OnJoin` and `OnAbandon`.
    #   * A player: one participant per player, each owning its own quests.
    #   * A team: one participant for the team, so its members share a single membership.
    #   * The match: one participant every player in the game contributes to.
    quest_participant<native><public> := class<abstract><unique><castable>:
        # Called after this participant has joined `Quest`.
        OnJoin<native><native_callable><protected>(Quest:quest, Info:quest_participant_info)<transacts>:void

        # Called as this participant abandons `Quest`, before the membership is removed; `Info` is the participation the dropped membership held.
        OnAbandon<native><native_callable><protected>(Quest:quest, Info:quest_participant_info)<transacts>:void

        # Called after a quest this participant is in has completed.
        OnComplete<native><native_callable><protected>(Quest:quest, Info:quest_participant_info, Reason:complete_objective_reason)<transacts>:void

        # Signaled when this participant joins a quest; sends the new `quest_membership`.
        JoinEvent<native><final><public>:listenable(quest_membership) = external {}

        # Signaled when this participant abandons a quest; sends the removed `quest_membership`.
        AbandonEvent<native><final><public>:listenable(quest_membership) = external {}

        # Signaled when a quest this participant is in completes.
        CompleteEvent<native><final><public>:listenable(quest_membership_complete_event_data) = external {}

    # A quest participant backed by an agent.
    agent_quest_participant<native><public> := class(quest_participant):
        # The agent this participant represents.
        Agent<native><public>:agent


    # Implemented by types that hold an `objective`.
    has_objective<native><public> := interface:
        # Replaces the objective.
        SetObjective<native_callable><public>(InObjective:objective)<transacts>:void = external {}

        # The objective this type holds.
        # Write it with `SetObjective`.
        var<protected> Objective<native><public>:objective

    # Lifecycle state of an objective.
    objective_state<native><public> := enum<open>:
        # The objective is not running and has not completed.
        Inactive
        # The objective is running and has not completed.
        Active
        # The objective has completed.
        Complete

    # Implement on an objective type that tracks contributing agents.
    has_objective_contributors<native><public> := interface:
        # Records `Agent` as a contributor.
        AddContributor<native_callable><public>(Agent:agent)<transacts>:void = external {}

        # Records that `Agent` no longer contributes.
        RemoveContributor<native_callable><public>(Agent:agent)<transacts>:void = external {}

        # Contributing agents, one record per `AddContributor` call.
        # Write them through `AddContributor` / `RemoveContributor`.
        var<protected> Contributors<native><public>:[]agent = external {}

    # Returned when an objective lifecycle call cannot be honored.
    objective_error<native><public> := class<abstract><computes><castable>:

    # Why an objective completed.
    complete_objective_reason<native><public> := class<abstract><castable>:

    # The objective's work was accomplished.
    succeed_objective_reason<native><public> := class(complete_objective_reason):

    # The objective's work can no longer be accomplished.
    fail_objective_reason<native><public> := class(complete_objective_reason):

    # Delivered by `objective.CompleteEvent`.
    objective_complete_event_data<native><public> := struct<epic_internal>:
        # The objective that completed.
        Objective<native><public>:objective

        # Why it completed.
        Reason<native><public>:complete_objective_reason

    # A unit of trackable work with an `Inactive`, `Active` and `Complete` lifecycle. Use it for anything from an objective that simply tracks a number to a complex nested objective made of other objectives.
    #   * Eliminate 10 enemies: one counter that completes at its target.
    #   * Hold the point for 60 seconds: time accumulated while a condition holds.
    #   * Clear the dungeon: nested objectives that complete in sequence or together.
    objective<native><public> := class<abstract><castable><unique>:
        # This objective's lifecycle state.
        var<private> State<native><public>:objective_state = external {}

        # Returns a `message` describing progress, for example `"3 / 10"`.
        GetProgress<native><native_callable><public>()<reads>:message

        # Signals `ProgressEvent`.
        SignalProgressEvent<native><final><protected>()<transacts>:void

        # Starts this objective; returns an error when it is already running or its type refuses to start it, otherwise the errors `CanActivate` returned.
        Activate<native><final><public>()<transacts>:result(void, []objective_error)

        # Succeeds if this objective may be activated; the default succeeds.
        # Veto by returning errors.
        CanActivate<native><native_callable><public>()<reads>:result(void, []objective_error)

        # Called when this objective starts.
        OnActivate<native><native_callable><protected>()<transacts>:void

        # Stops this objective; returns an error when it is not running, otherwise the errors `CanDeactivate` returned.
        Deactivate<native><final><public>()<transacts>:result(void, []objective_error)

        # Succeeds if this objective may be deactivated; the default succeeds.
        # Veto by returning errors.
        CanDeactivate<native><native_callable><public>()<reads>:result(void, []objective_error)

        # Called when this objective stops.
        OnDeactivate<native><native_callable><protected>()<transacts>:void

        # Reports this objective as complete for `Reason`; returns an error when its type refuses the report, otherwise the errors `CanComplete` returned.
        Complete<native><final><public>(Reason:complete_objective_reason)<transacts>:result(void, []objective_error)

        # Succeeds if this objective may be completed for `Reason`; the default succeeds.
        # Veto by returning errors.
        CanComplete<native><native_callable><public>(Reason:complete_objective_reason)<reads>:result(void, []objective_error)

        # Called after this objective is complete, possibly more than once.
        OnComplete<native><native_callable><protected>(Reason:complete_objective_reason)<transacts>:void

        # Signaled when this objective completes.
        CompleteEvent<native><final><public>:listenable(objective_complete_event_data) = external {}

        # Signaled when this objective's progress changes.
        ProgressEvent<native><final><public>:listenable(objective) = external {}

        # Signaled when this objective is activated.
        ActivateEvent<native><final><public>:listenable(objective) = external {}

        # Signaled when this objective is deactivated.
        DeactivateEvent<native><final><public>:listenable(objective) = external {}
SceneGraph<public> := module:
    # Verse path: /Verse.org/SceneGraph
    using {/Verse.org/Native}
    # Verse path: /Verse.org/SceneGraph
    # Entity client streaming modes
    entity_streaming_policy<native><public> := enum:
        # Entity will be spatially loaded.
        Spatial
        # Entity will be non-spatially loaded.
        NonSpatial
        # Entity will be always loaded.
        Persistent

    # Child entities client streaming modes
    children_streaming_policy<native><public> := enum:
        # Child entities are loaded atomically with their parent.
        Atomic
        # Child entities are loaded independently from their parent.
        Discrete

    # Verse path: /Verse.org/SceneGraph
    @predicts_compatible
    # Users to subscribe to, or await on, a DeltaTime based callback from one of the phases in a component's `TickEvents` object.
    execution_listenable<native><public> := class<epic_internal>(listenable(float)):
        # Suspends the current task until resumed by a matching call to `signalable.Signal`. Returns the event `payload`.
        Await<native><override>()<suspends>:float

        # Subscribe a callback function to this TickEvent phase. The input parameter to your function (DeltaTime) is the time that has passed between the last update and the current update.
        Subscribe<native><override>(Callback:type {_(:float):void})<transacts>:cancelable

    using {/Verse.org/Simulation}
    @available {MinUploadedAtFNVersion := 4100}
    @experimental
    # An easing function combined with a relative time window
    easing_window<native><public> := struct<concrete>:
        # Easing function to apply
        (/Verse.org/SceneGraph/easing_window:)Easing<native>:type {_(:float)<reads>:float} = external {}

        @editable
        # Duration of the easing window in seconds
        Duration<native>:float = external {}

        @editable
        # Offset of the easing window in seconds
        # The offset allows the window to be moved later or earlier relative to the easing modifier’s internal timeline.
        # For example, moving the ease-in window later (ie +Offset) would cause the blend to happen later - ie delay it.
        # For -ve offsets to ease-in and +ve offsets to ease-out, this has the effect of allowing ‘frozen’ states of targets
        # to be observed (for time-varying targets).
        Offset<native>:float = external {}

    @available {MinUploadedAtFNVersion := 4100}
    @experimental
    # Interface used to trigger easing behaviors
    easeable<public> := interface<epic_internal>(cancelable):
        # Trigger an ease-out.
        # Triggering an ease-out again when already easing-out, or when fully eased-out has no effect
        (/Verse.org/SceneGraph/easeable:)EaseOut<public>()<transacts>:void

        # Trigger an ease-out. If an easing_window is provided here, then it will override any previously provided window.
        # Triggering an ease-out again when already easing-out, or when fully eased-out has no effect
        (/Verse.org/SceneGraph/easeable:)EaseOut<public>(EaseOutWindow:easing_window)<transacts>:void

    # Verse path: /Verse.org/SceneGraph
    using {/Verse.org/Colors}
    using {/Verse.org/Assets}
    using {/Verse.org/SpatialMath}
    using {/Verse.org/Simulation/Tags}
    # Base class for authoring logic and data in the SceneGraph. Using components you
    # can author re-usable building blocks of logic and data which can then be added to
    # entities in the scene.
    # 
    # Components are a very low level building block which can be used in many ways.
    # For example:
    #   * Exposing engine level concepts like mesh or sound
    #   * Adding gameplay capabilities like damage or interaction
    #   * Storing an inventory for a character in the game
    # 
    # As components are generic there is no specific way that they must be used.
    # It is up to the needs of your experience if you use one big game component
    # or if you break up logic into many small components.
    # 
    # Classes deriving from component must also specify `<final_super>` to be added
    # to entities. This ensures the class will always derive directly from `component`.
    # Further subclassing of the initial derived component is allowed and does not require
    # specifying `<final_super>` on the derived classes.
    # 
    # Only one instance of a component from each subclass group can be added to an entity
    # at a time. For example, given this group of components, only one light_component can
    # exist on a single entity. To create multiple lights you should use multiple entities.
    # 
    #   light_component             := class<final_super>(component){}
    #   capsule_light_component     := class<final>(light_component){}
    #   directional_light_component := class<final>(light_component){}
    #   spot_light_component        := class<final>(light_component){}
    #   sphere_light_component      := class<final>(light_component){}
    #   rect_light_component        := class<final>(light_component){}
    # 
    # ==============================================================================
    # Component Lifetime
    # 
    #   Components move through a series of lifetime functions as they are added
    #   to entities, added to the scene, and begin running in the simulation. Components
    #   should override these methods to perform setup and run their simulation.
    # 
    #   As a component shuts down it will then move through shutdown version of these
    #   functions, giving users the opportunity to clean up any retained state on the
    #   component before it is disposed
    # .
    #   Lifetime Methods:
    #      OnAddedToScene
    #        OnBeginSimulation -> OnSimulate<suspends>
    #        OnEndSimulation
    #      OnRemovingFromScene
    # ==============================================================================
    component<native><public> := class<abstract><unique><castable><final_super_base>:
        # The parent entity of this component.
        #   * Components must have a parent entity pointer provided when being constructed.
        #   * Components cannot be moved between parents.
        Entity<native><public>:entity

        # Called when the component is added to the scene by parenting it under the simulation entity or another entity already in the scene.
        #   * Querying for components in the scene is valid after this phase completes.
        OnAddedToScene<native><native_callable><protected>():void

        # Called when the component begins simulating within the scene.
        #   * Use this to set up TickEvent callbacks or other setup that must be guaranteed to complete immediately.
        #   * `OnAddedToScene` is guaranteed to run before `OnBeginSimulation`.
        OnBeginSimulation<native><native_callable><protected>():void

        # Called when the component begins simulating within the scene.
        #   * Use this to add asynchronous/suspends update logic for a component.
        #   * `OnBeginSimulation` is guaranteed to run before `OnSimulate`.
        #   * `OnSimulate` will be cancelled before `OnEndSimulation`
        OnSimulate<native_callable><protected>()<suspends>:void = external {}

        # Called when the component ends simulation within the scene.
        #   * Simulation ends on a component when the experience resets, the parent entity is removed from the scene.
        #   * Cached TickEvents cancelables should be canceled in `OnEndSimulation`.
        #   * `OnSimulate` task will be canceled before `OnEndSimulation` is called.
        #   * `OnEndSimulation` is only called on components that have already had `OnBeginSimulation` called.
        OnEndSimulation<native><native_callable><protected>():void

        # Called when the component is about to be removed from the scene.
        #   * Components are removed from a scene when the parent entity is removed from the scene.
        #   * `OnRemovingFromScene` is only called on components that have already had `OnAddedToScene` called.
        OnRemovingFromScene<native><native_callable><protected>():void

        # Removes the component from the entity.
        #   * Removed components are removed from the scene and can only be added back to the same entity.
        #   * Flows through `OnEndSimulation`-> `OnRemovingFromScene`.
        RemoveFromEntity<native><final><public>():void

        # Succeeds if the component is currently in the scene.
        #   * After `OnAddedToScene` is called this call succeeds.
        #   * After `OnRemovingFromScene` is called this call fails.
        IsInScene<native><final><public>()<decides><reads>:void

        # Succeeds if the component is currently simulating.
        #   * After `OnBeginSimulation` is called this call succeeds.
        #   * After `OnEndSimulation` is called this call fails.
        IsSimulating<native><final><public>()<decides><reads>:void

        # Set callbacks to `TickEvents.PrePhysics` and `TickEvents.PostPhysics` to receive per-frame updates before and after physics is updated on your object.
        var<private> TickEvents<protected>:tick_events = external {}

        # Send a scene event to this component, invoking OnReceive.  Returns true if any participant consumed the event.
        SendDown<native><native_callable><final><public>(SceneEvent:scene_event):logic

        @available {MinUploadedAtFNVersion := 4000}
        # Respond to a scene event. Return true to consume the event and halt propagation to the next entity.
        OnReceive<native_callable><protected>(SceneEvent:scene_event):logic = external {}

    # An event which can be sent through the scene graph.
    scene_event<native><public> := interface:

    # Entities are the base object in the SceneGraph.
    #   * Objects in experiences are constructed of one or more entities.
    #   * Entities are hierarchical. You can query your parent using `GetParent` and add child entities using `AddEntities`.
    #   * Behavior is added to entities through `component`s. You can add new components using `AddComponents`.
    #   * The structure and content of entities is dynamic and be changed at any time through your experience
    # .
    # ==============================================================================
    # Deriving from entity
    # 
    #   In the SceneGraph system a class that derives from `entity` is also known as a prefab. Prefabs are useful when you
    #   want to spawn/re-use a collection of entities and components many times within your game. Primarily prefabs are
    #   authored through the editor, with their Verse classes generated as part of the build into the projects
    #   Assets.digest.verse file.
    # 
    #   While you can create base prefabs for common game object types like a vehicle or character, we highly recommended
    #   that you do not add code directly to the entity class, and instead keep logic in components. Keeping logic and data in
    #   components allows you to restructure your prefabs throughout production of your experience, without needing to massively
    #   refactor your class structure.
    entity<native><public> := class<concrete><unique><transacts><castable>(has_tags, @available {MinUploadedAtFNVersion := 4400} origin):
        # Returns the parent entity of this entity.
        #   * The parent entity controls the lifetime of its child entities and components. When an entity
        #     is removed from the scene, all its child entities and components will be removed as well.
        #   * Method fails if there is currently no parent entity.
        GetParent<native><final><public>()<decides><reads>:entity

        # Removes this entity from its parent. This is used to remove entities from the scene.
        #   * Components on this entity and its children will run through `OnEndSimulation` -> `OnRemovingFromScene`.
        #   * Entity can be added back later by using `NewParent.AddEntities`.
        RemoveFromParent<native><final><public>():void

        # Adds the provided entities as children of this entity.
        #   * If child entity already has a parent, removes the entity from its current parent and adds it to the new one.
        #   * Added child entities will move through their lifetime methods until they match the state of the new parent.
        AddEntities<native><final><public>(NewChildEntities:[]entity):void

        # Returns the child entities belonging to this entity which are accessible from the calling context.
        #   * This method only gets the direct entity children. To query multiple levels down the entity structure use
        #     the Find* query methods instead.
        GetEntities<native><final><public>()<reads>:[]entity

        # Succeeds and returns the child component of type `component_type` if it exists and is accessible from the calling context.
        #   Note: When called during the AddedToScene or BeginSimulation phase, it will make sure the returned component has achieved the corresponding phase.
        #   Fails if no component of `component_type` exists or can be accessed.
        GetComponent<native><final><public>(component_type:castable_subtype(component))<decides><reads>:component_type

        # Returns the child components belonging to this entity which are accessible from the calling context.
        GetComponents<native><final><public>()<reads>:[]component

        # Adds the provided components to the entity.
        #   * A component should only be added to the entity it was constructed with. Adding it to a different entity is not supported and should not be relied upon.
        #   * If a component is not allowed to be added to this entity it is skipped.
        #   Note: When called during the AddedToScene or BeginSimulation phase, it will make sure the added component has achieved the corresponding phase.
        #   * Components are added following these rules:
        #       1. All components are added to the entity child list.
        #       2. All components have `OnAddedToScene` called (if this entity is in the scene).
        #       3. All components have `OnBeginSimulation` called (if this entity is simulating).
        AddComponents<native><final><public>(Components:[]component):void

        @available {MinUploadedAtFNVersion := 4400}
        # Returns the global transform of this entity so that it can be used directly as the origin of another entity. See `transform_component`.
        GetTransform<override>()<transacts>:(/Verse.org/SpatialMath:)transform = external {}

        # Send a scene event to this entity and then up the hierarchy. First, SendDown/OnReceive will be invoked on each component on this entity. Next, SendUp will be invoked on this entity's parent. Consuming the event at any point will halt propagation. Returns true if any participant consumed the event.
        SendUp<native><native_callable><final><public>(SceneEvent:scene_event):logic

        # Send a scene event to this entity and then down the hierarchy. First, SendDown/OnReceive will be invoked on each component on this entity. Next, SendDown will be invoked on each child entity.  Consuming the event at any point will halt propagation. Returns true if any participant consumed the event.
        SendDown<native><native_callable><final><public>(SceneEvent:scene_event):logic

        # Adds a `tag` instance to this entity. Returns a `tag_key` that is uniquely associated with the added instance.
        AddTag<override><native><final>(Tag:tag)<transacts>:tag_key

        # Removes the tag instance associated with the `tag_key`, succeeds if an instance was removed, fails otherwise.
        RemoveTag<override><native><final>(Key:tag_key)<transacts><decides>:void

        # Removes all tag instances of type `tag_type`, succeeds if at least one instance was removed, fails otherwise.
        RemoveAllTags<override><native><final>(tag_type:castable_subtype(tag))<transacts><decides>:void

        # Removes all tag instances that are not of type `tag_type`, succeeds if at least one instance was removed, fails otherwise.
        RemoveAllTagsExcept<override><native><final>(tag_type:castable_subtype(tag))<transacts><decides>:void

        # Removes all tag instances that are not of any of the types in `tag_types`, succeeds if at least one instance was removed, fails otherwise.
        RemoveAllTagsExcept<override><native><final>(tag_types:[]castable_subtype(tag))<transacts><decides>:void

        # Succeeds if at least one tag of type `tag_type` is found in this container, fails otherwise.
        ContainsTag<override><native><final>(tag_type:castable_subtype(tag))<decides><reads>:void

        # Fails if at least one type in `tag_types` cannot be found in this container, succeeds otherwise. Note that this means that if `tag_types` is empty this call succeeds.
        ContainsAllTags<override><native><final>(tag_types:[]castable_subtype(tag))<decides><reads>:void

        # Succeeds if at least of the types in `tag_types` is found in this container, fails otherwise. Note that this means that if `tag_types` is empty this call fails.
        ContainsAnyTag<override><native><final>(tag_types:[]castable_subtype(tag))<decides><reads>:void

    @available {MinUploadedAtFNVersion := 4400}
    # Succeeds if the entity is currently in the scene.
    #   * Succeeds once the entity is added under the simulation entity or under another entity already in the scene.
    #   * Fails once the entity, or an entity above it, is removed from the scene with `RemoveFromParent`.
    #   * Callable from <predicts> code: code that keeps a reference to an entity can check it before it reads the entity.
    (InEntity:entity).IsInScene<native><public>()<decides><reads>:void

    @predicts_compatible
    # Reference type to editor defined prefab. Only generated digest code should reference this type.
    entity_prefab<native><public> := class<computes><epic_internal>:

    @available {MinUploadedAtFNVersion := 4300}
    # Refers to an entity without granting access to it.
    entity_handle<public> := class<computes><epic_internal>:
        # Returns the entity this handle refers to. Fails if the entity is not accessible.
        GetEntity<public>()<decides><reads>:entity = external {}

    @available {MinUploadedAtFNVersion := 4400}
    @experimental
    # Returns a handle that refers to the `Target` entity.
    MakeEntityHandle<constructor><public>(Target:entity)<computes>:entity_handle = external {}

    # Finds all descendant entities including `InEntity` that has any tags of type `tag_type`.
    # When querying from the simulation entity, the simulation entity itself is not included in the results.
    # The order of the returned entities is unspecified and subject to change.
    (InEntity:entity).FindDescendantEntitiesWithTag<native><public>(tag_type:castable_subtype(tag))<transacts>:generator(entity)

    # Finds all ancestor entities to `InEntity` that has any tags of type `tag_type`.
    # The order of the returned entities is unspecified and subject to change.
    (InEntity:entity).FindAncestorEntitiesWithTag<native><public>(tag_type:castable_subtype(tag))<transacts>:generator(entity)

    # Component that holds an icon for an entity.
    icon_component<native><public> := class<final_super>(component, has_icon):
        var Icon<override>:texture = external {}

        OnBeginSimulation<override>():void = external {}

        OnEndSimulation<override>():void = external {}

    # Interface to provide alternative origin to an entity which is defaulted to its parent. See `transform_component`
    origin<native><public> := interface<epic_internal>:
        GetTransform<native_callable><public>()<transacts>:(/Verse.org/SpatialMath:)transform

    # class to provide alternative origin to the 'transform_component' as an entity
    entity_origin<native><public> := class<final>(origin):
        @editable
        Entity<native><public>:entity

        GetTransform<override>()<transacts>:(/Verse.org/SpatialMath:)transform = external {}

    @available {MinUploadedAtFNVersion := 4000}
    # Rarity may be used by gameplay and presentation systems to classify and rank things.
    rarity<native><public> := class<castable><concrete><unique><allocates>:
        @editable
        Color<native><public>:color = external {}

    @available {MinUploadedAtFNVersion := 4000}
    common_rarity<public> := class<allocates>(rarity):

    @available {MinUploadedAtFNVersion := 4000}
    uncommon_rarity<public> := class<allocates>(common_rarity):
        Color<override>:color = external {}

    @available {MinUploadedAtFNVersion := 4000}
    rare_rarity<public> := class<allocates>(uncommon_rarity):
        Color<override>:color = external {}

    @available {MinUploadedAtFNVersion := 4000}
    epic_rarity<public> := class<allocates>(rare_rarity):
        Color<override>:color = external {}

    @available {MinUploadedAtFNVersion := 4000}
    legendary_rarity<public> := class<allocates>(epic_rarity):
        Color<override>:color = external {}

    @available {MinUploadedAtFNVersion := 4000}
    # Component that denotes the rarity of an entity.
    rarity_component<native><public> := class<final_super>(component):
        # The rarity of this entity. An entity can have only one rarity.
        var Rarity<public>:rarity = external {}

        OnBeginSimulation<override>():void = external {}

        OnEndSimulation<override>():void = external {}

    # Returns the simulation entity parent for this entity.
    #   * The simulation entity is the rootmost entity in an experience.
    #   * Fails if this entity is not currently in the scene.
    (InEntity:entity).GetSimulationEntity<native><public>()<transacts><decides>:entity

    @available {MinUploadedAtFNVersion := 4000}
    # A component that when attached to an entity allows for it to merge or 'stack' with other entities with compatible components.
    stackable_component<native><public> := class<abstract><final_super>(component):
        @editable_number(int) {MinValue := option {1}}
        # The current amount of this entity held in the stack.
        var<private> StackSize<native><public>:int = external {}

        @editable
        # The maximum amount this component can hold. If unset, it holds an unlimited amount.
        var<private> MaxStackSize<native><public>:?int = external {}

        # Sets the stack size of this component. If the provided stack size is invalid, e.g. negative or exceeding MaxStackSize, stack size will not change.
        SetStackSize<final><native><public>(NewStackSize:int)<transacts>:void

        # Sets the maximum stack size for this component. If NewMaxStackSize is false, stack size is unlimited. If ClampStackSize is true, StackSize will be clamped to NewMaxStackSize.
        SetMaxStackSize<final><native><public>(NewMaxStackSize:?int, ?ClampStackSize:logic = external {})<transacts>:void

        Split<native_callable><public>(Amount:int)<transacts><decides>:entity

        # Succeeds if this entity can be merged into the target entity. Merging an entity with itself will always fail. Note that merging should be checked in both directions!
        CanMergeInto<native_callable><public>(TargetEntity:entity)<decides><reads>:void = external {}

        # Attempts to merge this entity into the specified entity. Fails if entities cannot be merged.
        #  If TargetAmount is specified, only that amount will try to be merged into this entity. By default, the entire stack will try to merge.
        #  If the specified amount is invalid, the merge will fail.
        MergeInto<native_callable><public>(TargetEntity:entity, ?TargetAmount:?int = external {})<transacts><decides>:void = external {}

        ChangeStackSizeEvent<native><final><public>:listenable(change_stack_size_result) = external {}

        ChangeMaxStackSizeEvent<native><final><public>:listenable(change_max_stack_size_result) = external {}

        OnBeginSimulation<override>():void = external {}

        OnEndSimulation<override>():void = external {}

    @available {MinUploadedAtFNVersion := 4000}
    change_stack_size_result<native><public> := class<epic_internal>:
        StackableComponent<native><public>:stackable_component

        PreviousStackSize<native><public>:int

        CurrentStackSize<native><public>:int

    @available {MinUploadedAtFNVersion := 4000}
    change_max_stack_size_result<native><public> := class<epic_internal>:
        StackableComponent<native><public>:stackable_component

        PreviousMaxStackSize<native><public>:?int

        CurrentMaxStackSize<native><public>:?int

    # Merge Rules Interface. Implemented by components that want to participate in entity mergeability checks.
    has_merge_rules<public> := interface<unique>:
        AllowMergeInto<public>(TargetEntity:entity)<decides><reads>:void = external {}

        OnMergeInto<public>(TargetEntity:entity, MergeAmount:int)<transacts>:void = external {}

    @available {MinUploadedAtFNVersion := 4000}
    basic_stackable_component<native><public> := class(stackable_component):
        @editable
        # The prefab used when this entity merges with another or when it is split into a new instance.
        split_prefab_type<native><public>:castable_concrete_subtype(entity) = external {}

        Split<override>(Amount:int)<transacts><decides>:entity = external {}

        # Succeeds if this entity can be merged into the target entity. Merging an entity with itself will always fail.
        CanMergeInto<override>(TargetEntity:entity)<decides><reads>:void = external {}

    # Describes discrete phases of a frame update. Subscribe to members of the tick_events object to run code before or after the physics system has updated your object, allowing you to affect or react to these updates.
    tick_events<native><public> := class<epic_internal>:
        # Listen `PrePhysics` to run your code before the physics system has updated your object this frame.
        PrePhysics<native><public>:execution_listenable = external {}

        # Listen `PostPhysics` to run your code after the physics system has updated your object this frame.
        PostPhysics<native><public>:execution_listenable = external {}

    # Stores the transforms for an entity, which are used to position the entity.
    transform_component<native><public> := class<final><final_super>(component):
        # Current transform of the entity, globally referenced. Any value set at construction will be overrridden with the calculation from the Local Transform
        var GlobalTransform<public>:(/Verse.org/SpatialMath:)transform = external {}

        # LocalTransform to its parent/origin
        var LocalTransform<public>:(/Verse.org/SpatialMath:)transform = external {}

        # alternate origin than the default parent entity
        var Origin<public>:?origin = external {}

    # Returns the global transform of this entity, in the case the entity does not have a transform_component it will return the transform of the first parent that has a transform. From <predicts> code on a client, a transform that follows an origin other than an entity, itself or through an ancestor, refuses the read: a resimulation never rewinds what such an origin follows.
    (InEntity:entity).GetGlobalTransform<native><public>()<transacts>:(/Verse.org/SpatialMath:)transform

    # Returns the local transform of this entity, in the case the entity does not have a transform_component it will return identity
    (InEntity:entity).GetLocalTransform<native><public>()<transacts>:(/Verse.org/SpatialMath:)transform

    # Returns the origin of the entity in any, in the case the entity does not have a transform_component the method will fail
    (InEntity:entity).GetOrigin<native><public>()<transacts><decides>:origin

    # Sets the global transform of this entity, in the case the entity does not have a transform_component it will create one and set its global transform, except from <predicts> code on a client, which can't add one: give the entity its transform_component outside <predicts>. From <predicts> code on a client it moves the local copy, which the replicated transform later confirms or corrects, unless something outside Scene Graph drives that transform, such as a character's movement, or it follows an origin, itself or through an ancestor, where the write is refused.
    (InEntity:entity).SetGlobalTransform<native><public>(NewGlobalTransform:(/Verse.org/SpatialMath:)transform)<transacts>:void

    # Sets the local transform of this entity, in the case the entity does not have a transform_component it will create one and set its local transform
    (InEntity:entity).SetLocalTransform<native><public>(NewLocalTransform:(/Verse.org/SpatialMath:)transform)<transacts>:void

    # Sets the origin of this entity, in the case the entity does not have a transform_component it will create one and set its origin. This method fails if it recognized dependency recursion.
    (InEntity:entity).SetOrigin<native><public>(NewOrigin:origin)<transacts>:void

    # Resets the origin of this entity, which will now default to its parent
    (InEntity:entity).ResetOrigin<native><public>()<transacts>:void
    @available {MinUploadedAtFNVersion := 4110}
    # Camera body settings, e.g. sensor/film settings, shutter speed, etc.
    camera_body<native><public> := class<computes>:
        # Width of camera sensor in millimeters.
        SensorWidthMillimeters<native><public>:float = external {}

        # Height of camera sensor in millimeters.
        SensorHeightMillimeters<native><public>:float = external {}

        # Horizontal offset of camera sensor.
        SensorHorizontalOffsetMillimeters<native><public>:float = external {}

        # Vertical offset of camera sensor.
        SensorVerticalOffsetMillimeters<native><public>:float = external {}

        # The camera sensor sensitivity to light (ISO value, unitless). Only affects exposure while the camera state's `PhysicalCameraWeight` is above `0.5`.
        ISO<native><public>:float = external {}

        # Camera shutter speed, as the time in seconds the shutter stays open for each frame. Only affects exposure while the camera state's `PhysicalCameraWeight` is above `0.5`.
        ShutterSpeed<native><public>:float = external {}

    @available {MinUploadedAtFNVersion := 4110}
    # Constructor that clones an existing camera_body. Useful for writing camera modifiers as it makes it easier to create a camera_body that is a copy of another with some values modified.
    CloneCameraBody<constructor><public>(CameraBody:camera_body)<computes>:camera_body = external {}

    @available {MinUploadedAtFNVersion := 4110}
    # Represents the physical body, lens of the camera and other cinematographic qualities, such as sensor size, aspect ratio lock/constraint, focal length, focus distance, post-process settings, etc.
    camera_component<native><public> := class<final_super><abstract>(component):
        @editable
        # Camera modifiers allow the behavior of a camera to be modified with custom logic.
        # A camera modifier has an Evaluate function that takes in the current state of the camera (taking into account all previously executed modifiers) and returns the desired output camera state
        CameraModifiers<native><public>:modifier_stack(camera_state) = external {}

        @editable
        # Optionally override the near clipping plane distance, in centimeters. If not set then use the default settings.
        var NearClippingPlaneDistance<native><public>:?float = external {}

        # Get transition to use when exiting this camera mode to transition to `DestinationCamera`. `GetExitTransition` of the outgoing `camera_component` will always take precedence over the `GetEnterTransition` of the incoming `camera_component`.
        # Fails if this camera does not provide an exit transition, in which case the transition returned by `GetEnterTransition` of the incoming `camera_component` is used.
        # The default implementation always fails, which is expected to be the most typical use case. Override this function to successfully return a `camera_transition` if you want to explicitly control how this camera transitions out to another.
        GetExitTransition<native_callable><public>(DestinationCamera:camera_component)<transacts><decides>:camera_transition = external {}

        # Get transition to use when entering this camera mode from `SourceCamera`. Only used if `GetExitTransition` of `SourceCamera` fails.
        # Fails if this camera does not provide an enter transition, in which case the camera system instantly transitions to this `camera_component` without a blend.
        # The default implementation never fails, and returns a `camera_transition` with a quick linear blend.
        GetEnterTransition<native_callable><public>(SourceCamera:camera_component)<transacts><decides>:camera_transition = external {}

    @available {MinUploadedAtFNVersion := 4110}
    # Responsible for selecting a camera and blending when the active camera changes. 
    # The execution of the camera director is split into multiple layers. 
    #  
    #  * The Pre-Camera layer - These modifiers run before everything else and allow default values to be set before the rest of the camera system evaluates. 
    #  * The Main layer - The camera_component with the highest priority (defined by the priority given to AddCamera) executes here. 
    #  * The Post-Camera layer - These modifiers run on the accumulated result of the PreCamera and Main layers. This layer runs after any blending that may occur between active cameras, if we are currently transitioning between active camera_components. Intended to be the final Gameplay state of the camera system. 
    #  * The Presentation layer - These modifiers run on the accumulated result of the PreCamera, Main layer and Post-Camera layers. Intended for cosmetic effects like camera shake, that don't affect gameplay. 
    # 
    # Since a camera_director_component is a camera_component, camera directors can be nested. 
    # If the active camera is a camera director, then each layer of the entire active camera system will be evaluated in order. 
    # The entire Pre-Camera layer of all directors will evaluate, starting with the outermost director.
    # The active camera of the innermost director will then evaluate.
    # The entire Post-Camera layer of all directors will evaluate, starting with the outermost director.
    # The entire Presentation layer of all directors will evaluate, starting with the outermost director.
    # 
    # The CameraModifiers modifier stack that a camera_director_component inherits from camera_component never runs on the cameras added to the director.
    # It only defines the camera that a nested director shows while it has no active camera. That camera starts from the global transform of the director's entity.
    # A director that isn't nested, such as a player's own director, returns control to the game's own camera when it has no cameras, so its CameraModifiers have no effect.
    # To apply modifiers to every camera a director shows, add them to PostCameraModifiers or PresentationCameraModifiers instead.
    camera_director_component<native><public> := class<final_super>(camera_component):
        @editable
        @available {MinUploadedAtFNVersion := 4230}
        # Modifier stack containing modifiers that should run on the Pre-Camera layer before any camera_components are evaluated.
        # Useful for setting default values that you want to be shared by the entire camera system.
        PreCameraModifiers<native><public>:modifier_stack(camera_state) = external {}

        @editable
        @available {MinUploadedAtFNVersion := 4230}
        # Modifier stack containing modifiers that should run after the Pre-Camera and Main layers (the active camera_component) have been evaluated.
        # In the case where we are blending between cameras, the Post Camera modifiers will run on the blended output state after all blending cameras have been evaluated.
        # The Post Camera layer is useful for modifiers that you don't want to run multiple times when blending. Such as collision detection, or weapon recoil.
        PostCameraModifiers<native><public>:modifier_stack(camera_state) = external {}

        @editable
        @available {MinUploadedAtFNVersion := 4230}
        # Modifier stack containing modifiers that should run after the Pre-Camera, Main and Post-Camera layers.
        # The Presentation layer is intended to be used for purely cosmetic effects like camera shake. In future the intention is that you can use the PostCameraModifiers layer to define the "Gameplay" state of the camera system (for uses like aiming and character movement).
        # Purely cosmetic effects that you don't want to affect the player's aim or movement direction can live in the Presentation layer.
        PresentationCameraModifiers<native><public>:modifier_stack(camera_state) = external {}

        # Add a camera to the director. The camera with the highest priority will be chosen to be the active camera.
        # Fails if:
        #  * `Camera` is not added to an entity.
        #  * The entity `Camera` is attached to is not in the scene.
        #  * Adding `Camera` would (directly or indirectly) result in this `camera_director_component` being recursively added to itself.
        # Since a `camera_director_component` is a `camera_component`, camera directors can be nested to support more complex scenarios.
        AddCamera<native><public>(Camera:camera_component, Priority:rational)<transacts><decides>:cancelable

    @available {MinUploadedAtFNVersion := 4110}
    # Camera lens settings
    camera_lens<native><public> := class<computes>:
        # Focal length of the lens in millimeters.
        FocalLengthMillimeters<native><public>:float = external {}

        # Aperture of the lens in FStop.
        FStop<native><public>:float = external {}

        # Squeeze factor for anamorphic lenses.
        SqueezeFactor<native><public>:float = external {}

        # Number of blades of diaphragm.
        BladeCount<native><public>:int = external {}

        # Focus distance in centimeters. If not set, then depth of field will be disabled
        FocusDistance<native><public>:?float = external {}

    @available {MinUploadedAtFNVersion := 4110}
    # Constructor that clones an existing camera_lens. Useful for writing camera modifiers as it makes it easier to create a camera_lens that is a copy of another with some values modified.
    CloneCameraLens<constructor><public>(CameraLens:camera_lens)<computes>:camera_lens = external {}

    @available {MinUploadedAtFNVersion := 4110}
    # Modifier stack for camera state.
    camera_modifier_stack<native><public> := class(modifier_stack(camera_state)):
        # Returns a camera_state which is the input evaluated against each modifier in the stack, executed in stack order.
        Evaluate<native><override>(InValue:camera_state)<reads>:camera_state

    @available {MinUploadedAtFNVersion := 4110}
    # Base class for objects that can modify the output state of a camera.
    camera_modifier<native><public> := class(modifier(camera_state)):
        Evaluate<override><native_callable>(InValue:camera_state)<reads>:camera_state = external {}

    @available {MinUploadedAtFNVersion := 4110}
    # Describes the projection mode of a camera: Perspective, or Orthographic.
    camera_projection_mode<native><public> := enum<open>:
        # Perspective projection, where objects further from the camera appear smaller. Field of view is controlled by `perspective_camera_component.FieldOfView`.
        Perspective
        # Orthographic projection, where objects appear the same size regardless of their distance from the camera. Visible width is controlled by `orthographic_camera_component.OrthographicProjectionWidth`.
        Orthographic

    @available {MinUploadedAtFNVersion := 4110}
    # Represents the entire state of a camera. It is used by the camera modifier API to allow modification of the output state of a camera.
    camera_state<native><public> := class<final><computes>:
        # Render location of the camera. This render location can be modified by camera directions (like camera shakes), without modifying the physical location of any camera entity.
        RenderLocation<native><public>:(/Verse.org/SpatialMath:)vector3

        # Render rotation of the camera. This render rotation can be modified by camera directions (like camera shakes), without modifying the physical location of any camera entity.
        RenderRotation<native><public>:(/Verse.org/SpatialMath:)rotation

        # Determines how wide the camera projects in orthographic mode, in centimeters - Used only if projection mode is orthographic.
        OrthographicProjectionWidth<native><public>:float = external {}

        # Physical camera body settings.
        Body<native><public>:camera_body = external {}

        # Physical camera lens settings.
        Lens<native><public>:camera_lens = external {}

        # Projection mode - perspective or orthographic.
        ProjectionMode<native><public>:camera_projection_mode = external {}

        # How much to apply physical camera settings, from `0.0` (not applied) to `1.0` (fully applied). Values outside this range are clamped.
        PhysicalCameraWeight<native><public>:float = external {}

        # Near clipping plane distance override, in centimeters. If not set then use the default settings.
        NearClippingPlaneDistance<native><public>:?float = external {}

    @available {MinUploadedAtFNVersion := 4110}
    # Constructor that clones an existing camera_state. Useful for writing camera modifiers as it makes it easier to create a camera_state that is a copy of another with some values modified.
    CloneCameraState<constructor><public>(CameraState:camera_state)<computes>:camera_state = external {}

    @available {MinUploadedAtFNVersion := 4110}
    # Controls the initial orientation of the incoming camera when a `camera_transition` starts.
    camera_transition_initial_orientation<native><public> := enum<open>:
        # Orient the incoming camera in the same direction as the outgoing camera.
        PreviousYawPitch
        # Make the incoming camera point at the same target as the outgoing camera's target on its last frame.
        PreviousAbsoluteTarget
        # Make the incoming camera point at the outgoing camera's target on its last frame, offset by how much the camera's context has moved and turned since that frame.
        PreviousRelativeTarget

    @available {MinUploadedAtFNVersion := 4110}
    # Controls how a camera mode transitions to another.
    camera_transition<native><public> := class<concrete>:
        @editable
        # Controls how the camera transition blends between the outgoing camera and incoming camera.
        Blend<native><public>:camera_mode_blend = external {}

        @editable
        # Sets the duration of the camera transition, in seconds.
        Duration<native><public>:float = external {}

    @available {MinUploadedAtFNVersion := 4110}
    # Configurable blend between two camera modes.
    camera_mode_blend<native><public> := class<concrete>:

    @available {MinUploadedAtFNVersion := 4110}
    # Instantly snap to target mode.
    camera_mode_blend_pop<native><public> := class<concrete>(camera_mode_blend):

    @available {MinUploadedAtFNVersion := 4110}
    # Linear blend between camera modes.
    camera_mode_blend_linear<native><public> := class<concrete>(camera_mode_blend):

    @available {MinUploadedAtFNVersion := 4110}
    # Camera mode blend that uses the smoothstep function to blend between the two camera modes.
    camera_mode_blend_smoothstep<native><public> := class<concrete>(camera_mode_blend):

    @available {MinUploadedAtFNVersion := 4110}
    # Camera mode blend that uses the smootherstep function to blend between the two camera modes.
    camera_mode_blend_smootherstep<native><public> := class<concrete>(camera_mode_blend):

    @available {MinUploadedAtFNVersion := 4110}
    # Camera mode blend that attempts to orbit around the camera's pivot point.
    camera_mode_blend_orbit<native><public> := class<concrete>(camera_mode_blend):
        # The underlying blend used by the orbit blend. This controls how the interpolation is performed during the orbit blend.
        DrivingBlend<native><public>:camera_mode_blend = external {}

    @available {MinUploadedAtFNVersion := 4110}
    # Simple orthographic camera.
    orthographic_camera_component<native><public> := class<final_super>(camera_component):
        @editable
        # Determines how wide the camera projects in orthographic mode, in centimeters
        var OrthographicProjectionWidth<native><public>:float = external {}

    @available {MinUploadedAtFNVersion := 4110}
    # Simple perspective camera.
    perspective_camera_component<native><public> := class<final_super>(camera_component):
        @editable
        # Horizontal field of view in radians, specified for an aspect ratio of 16:9. This is then used to calculate an effective horizontal field of view for the display’s real aspect ratio. 
        # If for example the screen is an ultrawide (21:9, or 32:9 being common ultrawide aspect ratios), then in practice the actual horizontal field of view will be wider. 
        # This is known as the Hor+ view scaling method and is generally accepted to be the best solution for ultrawide displays.
        var FieldOfView<native><public>:float = external {}

    @available {MinUploadedAtFNVersion := 4110}
    # Camera that is physically based, determining its view properties in a manner more consistent with a physical camera
    physical_camera_component<native><public> := class<final_super>(camera_component):
        # Camera’s body settings.
        #  This contains sensor settings, e.g. film or digital camera sensor, shutter speed, etc
        var Body<public>:camera_body = external {}

        # Lens of the camera
        var Lens<public>:camera_lens = external {}

    # Verse path: /Verse.org/SceneGraph
    # Finds all descendant entities including `InEntity` of type `entity_type`.
    # The order of the returned entities is unspecified and subject to change.
    (InEntity:entity).FindDescendantEntities<native><public>(entity_type:castable_subtype(entity))<transacts>:generator(entity_type)

    # Finds all descendant entities including `InEntity` containing a component of type `component_type`.
    # The order of the returned entities is unspecified and subject to change.
    (InEntity:entity).FindDescendantEntitiesWithComponent<native><public>(component_type:castable_subtype(component))<transacts>:generator(entity)

    # Finds all components attached to descendant entities to and including `InEntity` of type `component_type`.
    # The order of the returned components is unspecified and subject to change.
    (InEntity:entity).FindDescendantComponents<native><public>(component_type:castable_subtype(component))<transacts>:generator(component_type)

    # Finds all ancestor entities to `InEntity` of type `entity_type`.
    # The order of the returned entities is unspecified and subject to change.
    (InEntity:entity).FindAncestorEntities<native><public>(entity_type:castable_subtype(entity))<transacts>:generator(entity_type)

    # Finds all ancestor entities to `InEntity` containing a component of type `component_type`.
    # The order of the returned entities is unspecified and subject to change.
    (InEntity:entity).FindAncestorEntitiesWithComponent<native><public>(component_type:castable_subtype(component))<transacts>:generator(entity)

    # Finds all components attached to ancestor entities to `InEntity` of type `component_type`.
    # The order of the returned components is unspecified and subject to change.
    (InEntity:entity).FindAncestorComponents<native><public>(component_type:castable_subtype(component))<transacts>:generator(component_type)
    @available {MinUploadedAtFNVersion := 4100}
    @experimental
    # A modifier of skeletons, used to animate meshes using skeletal animation
    skeletal_animation<native><public> := class<castable><epic_internal>(modifier(skeleton)):
        Evaluate<native><override>(InValue:skeleton)<reads>:skeleton

    @available {MinUploadedAtFNVersion := 4100}
    @experimental
    play_skeletal_animation_result<public> := struct<epic_internal>:
        # The skeletal_animation that was played
        Animation:skeletal_animation

        # An easeable interface used to control blending
        Easeable:easeable

    @available {MinUploadedAtFNVersion := 4100}
    @experimental
    # Play a skeletal_animation on an entity
    (Entity:entity).PlaySkeletalAnimation<public>(Animation:skeletal_animation, ?EaseInWindow:easing_window = external {}, ?EaseOutWindow:easing_window = external {})<transacts><decides>:play_skeletal_animation_result = external {}

    @available {MinUploadedAtFNVersion := 4100}
    @experimental
    # Skeletons are collections of bones & sets/chains
    skeleton<native><public> := class<epic_internal>:

    # An interactable component with a composable feature set.
    basic_interactable_component<native><public> := class(interactable_component):
        # Attempt to cancel an interaction. Fails if the supplied agent is not currently interacting with the component.
        Cancel<native><public>(Agent:agent)<transacts><decides>:void

        # Attempt to succeed at an interaction. Success will also happen automatically after InteractDuration has elapsed after starting an interaction. Fails if the supplied agent is not currently interacting with the component.
        Succeed<native><public>(Agent:agent)<transacts><decides>:void

        # Get the remaining cooldown of the interactable for the supplied agent. This returns the duration left in seconds of either the shared or per agent cooldown, whichever is greater. Returns the same value when called multiple times within a transaction.
        GetRemainingCooldownDurationAffectingAgent<native><public>(Agent:agent):float

        # The agents which are currently interacting with this interactable.
        var<private> InteractingAgents<native><public>:[]agent = external {}

        @available {MinUploadedAtFNVersion := 4020}
        InteractMessage<override>(Agent:agent)<decides><reads>:message = external {}

        @available {MinUploadedAtFNVersion := 4020}
        @editable
        # Message shown if CanInteract succeeds.
        var CanInteractMessage<public>:message = external {}

        @available {MinUploadedAtFNVersion := 4020}
        @editable
        # Message shown if CanInteract fails.
        var CannotInteractMessage<public>:message = external {}

        @editable
        # Cooldowns begin elapsing on successful interactions. A cooldown which applies for all attempts to interact on this component.
        Cooldown<native><public>:?interactable_cooldown = external {}

        @editable
        # Cooldowns begin elapsing on successful interactions. A cooldown which applies for future attempts to interact on this component by the agent which succeeded.
        CooldownPerAgent<native><public>:?interactable_cooldown_per_agent = external {}

        @editable
        # Success limits prevent new interactions once the component has been successfully interacted with a specified number of times.
        SuccessLimit<native><public>:?interactable_success_limit = external {}

        @editable
        # An interaction with a duration does not succeed until the duration has elapsed, and success is not guaranteed as it can be canceled while the duration is active.
        InteractableDuration<native><public>:?interactable_duration = external {}

    # Used to handle general interaction.
    interactable_component<native><public> := class<final_super>(component, enableable):
        # Enable interaction with the component.
        Enable<native><override>():void

        # Disable interaction with the component. Disabled components do not provide interaction prompts.
        Disable<native><override>():void

        # Succeeds if the component is enabled, fails if it’s disabled.
        IsEnabled<native><override>()<transacts><decides>:void

        # Event fires when a successful interaction starts. Sends the interacting agent. InteractDuration at or below 0 makes this event identical to InteractSucceededEvent.
        StartedEvent<native><public>:listenable(agent) = external {}

        # Event fires when an interaction has completed successfully. Sends the formerly interacting agent. InteractDuration at or below 0 makes this event identical to InteractStartedEvent.
        SucceededEvent<native><public>:listenable(agent) = external {}

        # Event fires when an interaction has ended before completing successfully. Sends the formerly interacting agent. interactable_component cannot be canceled, this event is provided for subclasses to fire where appropriate.
        CanceledEvent<native><public>:listenable(agent) = external {}

        # Attempt to start an interaction. Fails if the agent does not pass the CanInteract function.
        Start<final><public>(Agent:agent)<transacts><decides>:void = external {}

        # Fires the StartedEvent event.
        SignalStartEvent<native><protected>(Agent:agent)<transacts>:void

        # Fires the SucceededEvent event.
        SignalSucceedEvent<native><protected>(Agent:agent)<transacts>:void

        # Fires the CanceledEvent event.
        SignalCancelEvent<native><protected>(Agent:agent)<transacts>:void

        # Called from Start if CanInteract pass successfully to start the interaction. Overriding this function will allow you to create a custom interaction behaviour.
        OnStarted<native><native_callable><protected>(Agent:agent)<transacts><decides>:void

        # Returns whether the specified agent can interact.
        CanInteract<native><native_callable><public>(Agent:agent)<decides><reads>:void

        # Returns an appropriate message to display to players to communicate the current state of the interactable.
        InteractMessage<native><native_callable><public>(Agent:agent)<decides><reads>:message

    # Used to set a cooldown when interacted.
    interactable_cooldown<native><public> := class<concrete>:
        @editable
        # The number of seconds after a successful interaction, before being able to initiate a subsequent interaction for anyone.
        # This is only used if duration is greater than 0.0. Modifying this does not affect the RemainingDuration.
        # When a cooldown starts on the component all other interactions are canceled.
        var Duration<native><public>:float = external {}

        # The remaining cooldown, in seconds, before new interactions can be initiated on this component.
        var<public> RemainingDuration<public>:float = external {}

        # Event which fires when the shared cooldown expires.
        ExpiredEvent<native><public>:listenable(tuple()) = external {}

    # Used to set a cooldown per agent when interacted.
    interactable_cooldown_per_agent<native><public> := class<concrete>:
        @editable
        # The duration in seconds after a successful interaction, before the interacting agent can initiate a subsequent interaction.
        # This is only used if the duration is greater than 0.0. Modifying this does not affect the cooldown remaining for an agent already on cooldown.
        # This property gives other agents time to interact, when there is a limited number of Simultaneous Interactors.
        var Duration<native><public>:float = external {}

        @deprecated {Message := "Use `GetRemainingDurationForAgent` instead."}
        # Deprecated. The cooldown remaining, in seconds, before a particular agent is able to initiate an interaction on this component. Use GetRemainingDurationForAgent instead.
        var<private> RemainingDuration<native><public>:[agent]float = external {}

        # Event which fires when the per agent cooldown expires. Sends the agent which was previously affected by the cooldown.
        ExpiredEvent<native><public>:listenable(agent) = external {}

        @available {MinUploadedAtFNVersion := 4300}
        # Set the remaining per agent cooldown duration in seconds, for the agent supplied.When a cooldown starts on the component for an agent, if there is an in progress interaction for that agent, it is canceled.
        SetRemainingDurationForAgent<final><native><public>(Agent:agent, InRemainingDuration:float)<transacts>:void

        @available {MinUploadedAtFNVersion := 4300}
        # Get the remaining per agent cooldown duration in seconds, for the agent supplied. Returns zero when that agent has no cooldown running.
        GetRemainingDurationForAgent<final><native><public>(Agent:agent)<transacts>:float

    # Used to set an interaction duration.
    interactable_duration<native><public> := class<concrete>:
        # The number of seconds an agent must spend interacting with the object to successfully complete an interaction.
        # 0.0 or less results in an immediate successful interaction.
        # If set during an interaction, the value given will be used for the next interaction and the remaining duration will be updated subtracting the new given value with the current time elapsed.
        # If the subtraction were zero or less it will immediately conclude.
        var InteractDuration<public>:float = external {}

        # The max number of simultaneous interactors. A value of false is unlimited.  This value represents how many agents may have active interactions.
        # If this changes to a value less than the current number of active interactions, those interactions are not canceled but new interactions will not start.
        var MaxSimultaneousInteractors<public>:?int = external {}

        # Returns an agent’s remaining duration, in seconds, for interaction. Fails if the agent is not interacting with this component.Returns the same value when called multiple times within a transaction.
        GetRemainingInteractDurationForAgent<final><native><public>(Agent:agent)<decides><reads>:float

        # Sets an agent’s remaining duration, in seconds, for interaction. Fails if the agent is not interacting with this component.
        SetRemainingInteractDurationForAgent<final><native><public>(Agent:agent, RemainingDuration:float)<transacts>:void

    # Used to set a limit of times to interact.
    interactable_success_limit<native><public> := class<concrete>:
        # The number of times the component can be successfully interacted with. A value of false is unlimited.
        # When SuccessfulInteractionCount reaches MaxSuccessfulInteractions all active interactions are canceled, and the component cannot be interacted with.
        var MaxSuccessfulInteractions<public>:?int = external {}

        # The number of times this component has had a successful interaction.
        var SuccessfulInteractionCount<public>:int = external {}

        # Resets the counter for the times this component has had a successful interaction.
        ClearSuccessfulInteractionCount<native><public>()<transacts>:void

    # A `capsule_light_component` emits light in all directions into the scene from a capsule shaped source with a specified radius and length. A radius and length of 0 makes it a point light. You can use these
    # to simulate any kind of light sources that emit in all directions and need an elongated source shape, such as a long light bulb.
    capsule_light_component<native><public> := class<final>(light_component):
        # Set the visible light intensity emitted in SI unit Candela.
        # Specified before ColorFilter (which multiplies each color component after the intensity calculation and can change the effective intensity of the light).
        var Intensity<public>:float = external {}

        # The bounds of the light's visible influence. This clamping of the light's influence is not physically correct but very important for performance,
        # larger lights cost more. The light falloff is based on Inverse Square law. Towards the tail end of the AttenuationRadius,
        # there is an additional smoothing factor to fade out the light contribution to 0 to avoid a hard cutoff.
        var AttenuationRadius<public>:?float = external {}

        # Radius of the source capsule shape in centimeters around the local Z axis. Note that light shapes which intersect shadow casting geometry can cause shadowing artifacts.
        var SourceRadius<public>:float = external {}

        # Length of the source capsule shape in centimeters along the local Z axis. Note that light shapes which intersect shadow casting geometry can cause shadowing artifacts.
        var SourceLength<public>:float = external {}

    # Specifies how a collision volume pair should interact. See collision_profile.
    collision_interaction<native><public> := enum:
        # The pair will not be detected by Overlap and Sweep queries. The pair will not collide in the physics simulation.
        Ignore
        # The pair will be detected by Overlap and Sweep queries. The pair will not collide in the physics simulation.
        Overlap
        # The pair will be detected by Overlap and Sweep queries. The pair will collide in the physics simulation.
        Block

    # Every volume has a collision channel as part of its collision_profile. It is used to determine how two volumes interact. See collision_profile.
    collision_channel<native><public> := class<concrete><epic_internal>:

    # An alias for the function type used to map a collision_channel to a collision_interaction used by  collision_profile.
    collision_channel_to_interaction<public> := type {_(:collision_channel)<computes>:collision_interaction}

    # A collision profile determines how a volume interacts with other volumes for Overlap queries, Sweep queries, and physics simulation. When two volumes are being tested to see how they interact, the algorithm looks like this:
    #    GetInteraction(A:collision_profile, B:collision_profile):collision_interaction = 
    #        InteractionA = B.GetChannelInteraction(A.Channel) 
    #        InteractionB = A.GetChannelInteraction(B.Channel) 
    #        return Min(InteractionA, InteractionB) 
    collision_profile<native><public> := class<concrete>:
        # The collision channel for the owning object.
        Channel<native><public>:collision_channel = external {}

        # How the owning object should interact with other objects.GetChannelInteraction is a function which maps a collision_channel to a collision_interaction. It can be implemented as an simple sequence of if statements. For example, to block all channels except camera:
        #     BlockAllIgnoreCamera(Channel:collision_channel)<computes>:collision_interaction =
        #         if (CollisionChannels.camera[Channel]):
        #             return collision_interaction.Ignore
        #         return collision_interaction.Block
        #     MyProfile<public>:collision_profile = MakeCollisionProfile(CollisionChannels.dynamic, BlockAllIgnoreCamera)
        GetChannelInteraction<native><public>:collision_channel_to_interaction = external {}

    # Module import path: /Verse.org/SceneGraph/CollisionChannels
    # The set of built-in collision_channels. This is a closed set for now.
    CollisionChannels<public> := module:
        stationary<native><public> := class(collision_channel):

        dynamic<native><public> := class(collision_channel):

        avatar<native><public> := class(collision_channel):

        visibility<native><public> := class(collision_channel):

        camera<native><public> := class(collision_channel):

        physics<native><public> := class(collision_channel):

    # Module import path: /Verse.org/SceneGraph/CollisionProfiles
    # A set of useful collision profiles. New profiles can be created in Verse code
    CollisionProfiles<public> := module:
        # Stationary collision channel, Ignore all channels
        StationaryIgnoreAll<public>:collision_profile = external {}

        # Stationary collision channel, Overlap all channels
        StationaryOverlapAll<public>:collision_profile = external {}

        # Stationary collision channel, Block all channels
        StationaryBlockAll<public>:collision_profile = external {}

        # Dynamic collision channel, Ignore all channels
        DynamicIgnoreAll<public>:collision_profile = external {}

        # Dynamic collision channel, Overlap all channels
        DynamicOverlapAll<public>:collision_profile = external {}

        # Dynamic collision channel, Block all channels
        DynamicBlockAll<public>:collision_profile = external {}

        # Stationary collision channel, Block all channels except visibility (used for e.g., invisible wall, glass)
        StationaryBlockVisible<public>:collision_profile = external {}

        # Visibility collision channel, Overlap all channel (used for e.g., visibility testing)
        VisibilityOverlapAll<public>:collision_profile = external {}

    # The results of an overlap query. See entity.FindOverlapHits(). We will get one overlap_hit for each intersection of any volume in SourceVolumes with any other volume.
    overlap_hit<native><public> := struct<epic_internal>:
        # The source component and volume (query input). For compound inputs (like an entity hierarchy) this will be a component/volume in that hierarchy. The SourceTransform is the transform of SourceVolume used for the overlap test. For single volume inputs like a sphere, the Source volume and transform are just the inputs to the overlap test, and the component is false.
        SourceComponent<native><public>:?component

        # The source volume (query input)
        SourceVolume<native><public>:collision_volume

        # The source volume transform
        SourceGlobalTransform<native><public>:(/Verse.org/SpatialMath:)transform

        # The component that was hit by SourceVolume
        TargetComponent<native><public>:component

        # The volume that was hit by SourceVolume
        TargetVolume<native><public>:collision_element

        @available {MinUploadedAtFNVersion := 4300}
        # Handle to the mesh part on the source end of the hit
        SourceMeshHandle<public>:mesh_part_handle

        @available {MinUploadedAtFNVersion := 4300}
        # Handle to the mesh part on the target end of the hit
        TargetMeshHandle<public>:mesh_part_handle

    # The results of a sweep query. See entity.FindSweepHits(). We will get one sweep_hit for each intersection of any volume in SourceVolumes with any other volume.
    sweep_hit<native><public> := struct<epic_internal>:
        # The source component and volume (query input). For compound inputs (like an entity hierarchy) this will be a component/volume in that hierarchy. The SourceGlobalTransform is the transform of SourceVolume at the start of the sweep. For single volume inputs like a sphere, the volume and transform are just the inputs to the sweep, and the component is false.
        SourceComponent<native><public>:?component

        # The source volume (query input).
        SourceVolume<native><public>:collision_volume

        # The source volume transform at the start of the sweep.
        SourceStartGlobalTransform<native><public>:(/Verse.org/SpatialMath:)transform

        # The world-space translation (relative to SourceStartGlobalTransform) of SourceVolume when it touches TargetVolume.
        SourceHitTranslation<native><public>:(/Verse.org/SpatialMath:)vector3 = external {}

        # The component that was hit by SourceVolume.
        TargetComponent<native><public>:component

        # The volume that was hit by SourceVolume.
        TargetVolume<native><public>:collision_element

        @available {MinUploadedAtFNVersion := 4300}
        # Handle to the mesh part on the source end of the hit
        SourceMeshHandle<public>:mesh_part_handle

        @available {MinUploadedAtFNVersion := 4300}
        # Handle to the mesh part on the target end of the hit
        TargetMeshHandle<public>:mesh_part_handle

        # The Distance along the sweep at which SourceVolume touches TargetVolume.
        SourceHitDistance<native><public>:float = external {}

        # The point of contact between SourceVolume and TargetVolume.
        ContactPosition<native><public>:(/Verse.org/SpatialMath:)vector3 = external {}

        # The normal on TargetVolume at the HitPosition.
        ContactNormal<native><public>:(/Verse.org/SpatialMath:)vector3 = external {}

        # If TargetVolume is a polygonal object (mesh, convex hull, etc.) and the contact point is on an edge or vertex, this is the most-opposing face normal of the faces that share that edge or vertex. Otherwise it is the same as HitNormal.
        ContactFaceNormal<native><public>:(/Verse.org/SpatialMath:)vector3 = external {}

    @available {MinUploadedAtFNVersion := 4300}
    @experimental
    contact_point<native><public> := struct<epic_internal>:
        ContactPosition<native><public>:(/Verse.org/SpatialMath:)vector3 = external {}

        ContactNormal<native><public>:(/Verse.org/SpatialMath:)vector3 = external {}

        ContactImpulse<native><public>:(/Verse.org/SpatialMath:)vector3 = external {}

        ContactDepth<native><public>:float = external {}

    @available {MinUploadedAtFNVersion := 4300}
    @experimental
    # The result of a collision in the physics engine. See has_collision::GetCollisionEvent()
    collision_hit<native><public> := struct<epic_internal>:
        @available {MinUploadedAtFNVersion := 4300}
        # Handle to the mesh part on the source end of the hit
        SourceMeshHandle<public>:mesh_part_handle

        @available {MinUploadedAtFNVersion := 4300}
        # Handle to the mesh part on the target end of the hit
        TargetMeshHandle<public>:mesh_part_handle

        # Array of physical contact points between the two meshes/mesh_parts.
        ContactPoints<native><public>:[]contact_point

    # Collision Volumes represent the collision shapes of meshes. They can be detected by Overlap and Sweep queries and generate collisions in the physics simulation.
    collision_volume<native><public> := class<abstract>:
        # Enable/disable collision on this volume.
        var Collidable<public>:logic = external {}

        # Enable/disable spatial queries against this volume.
        var Queryable<public>:logic = external {}

        # Get the transform of this volume in the space of its owner (usually a component on an entity)
        GetLocalTransform<public>()<transacts>:(/Verse.org/SpatialMath:)transform = external {}

        # Set the transform of this volume in the space of its owner (usually a component on an entity)
        SetLocalTransform<public>(NewLocalTransform:(/Verse.org/SpatialMath:)transform)<transacts>:void = external {}

    # Base class for collision_volumes that consist of a single volume with a single collision_profile and collision_material for the whole volume. This covers most volume types used in queries and physics, except compound types like a mesh. A query will always return an element rather than a general volume. For example when colliding with a mesh, the element will be a collision_triangle, which is a collision_element and has a single material, rather than a collision_triangle_mesh, which is not an element and has a material palette.
    collision_element<native><public> := class<abstract>(collision_volume):
        # The collision_profile for this volume.
        var CollisionProfile<public>:collision_profile = external {}

    # A collision capsule aligned along the Z axis.
    collision_capsule<native><public> := class(collision_element):
        # The radius of the capsule
        var Radius<public>:float = external {}

        # The length of the capsule's cylindrical section (distance between the two end cap centers)
        var Length<public>:float = external {}

    # A collision sphere.
    collision_sphere<native><public> := class(collision_element):
        # The radius of the sphere
        var Radius<public>:float = external {}

    # A collision point.
    collision_point<native><public> := class<concrete>(collision_element):

    # An axis-aligned collision box.
    collision_box<native><public> := class(collision_element):
        var Extents<public>:(/Verse.org/SpatialMath:)vector3

    @available {MinUploadedAtFNVersion := 4300}
    # Refers to a component of type `t` without granting access to it.
    component_handle<public>(t:subtype(component)) := class<computes><epic_internal>(entity_handle):
        (/Verse.org/SceneGraph/component_handle:)SceneGraph_component_handle_Variance<private>():tuple(t, t) = external {}

        # Returns the component this handle refers to. Fails if it is unset or not accessible.
        GetComponent<public>()<decides><reads>:t = external {}

    # A `directional_light_component` simulates light that is being emitted from a source that is infinitely far away. This means that all shadows cast by this light will be parallel, making this the ideal choice for simulating sunlight.
    directional_light_component<native><public> := class<final>(light_component):
        # Intensity of the light hitting the surface. In Lux (Lumen per square meter).
        var Illuminance<public>:float = external {}

        # Angle subtended by light source in degrees (also known as angular diameter). Defaults to 0.5357 which is the angle for our sun.
        var SourceAngleDegrees<public>:float = external {}

    # Module import path: /Verse.org/SceneGraph/KeyframedMovement
    # Animate Scene Graph entities with keyframes.
    KeyframedMovement<public> := module:
        using {/Verse.org/Simulation}
        using {/Verse.org/SpatialMath}
        using {/Verse.org/Native}
        # Base class for an animation easing function.
        easing_function<native><public> := class<abstract><computes><epic_internal>:
            Evaluate<native><public>(Input:float):float

        @ignore_constructor_access_specifier
        # Cubic bezier easing function. See CubicBezierEasingFunctions for some basic easing values.
        cubic_bezier_easing_function<native><public> := class<concrete><computes><epic_internal>(easing_function):
            X0<native><public>:float = external {}

            Y0<native><public>:float = external {}

            X1<native><public>:float = external {}

            Y1<native><public>:float = external {}

            Evaluate<native><override>(Input:float):float

        # `Linear` animations move at a constant speed.
        linear_easing_function<native><public> := class<final><concrete><computes>(cubic_bezier_easing_function):
            X0<override>:float = external {}

            Y0<override>:float = external {}

            X1<override>:float = external {}

            Y1<override>:float = external {}

        # `Ease` animations start slowly, speed up, then end slowly. The speed of the animation is slightly slower at the end than the start.
        ease_cubic_bezier_easing_function<native><public> := class<final><concrete><computes>(cubic_bezier_easing_function):
            X0<override>:float = external {}

            Y0<override>:float = external {}

            X1<override>:float = external {}

            Y1<override>:float = external {}

        # `EaseIn` animations start slow, then speed up towards the end.
        ease_in_cubic_bezier_easing_function<native><public> := class<final><concrete><computes>(cubic_bezier_easing_function):
            X0<override>:float = external {}

            Y0<override>:float = external {}

            X1<override>:float = external {}

            Y1<override>:float = external {}

        # `EaseOut` animations start fast, then slow down towards the end.
        ease_out_cubic_bezier_easing_function<native><public> := class<final><concrete><computes>(cubic_bezier_easing_function):
            X0<override>:float = external {}

            Y0<override>:float = external {}

            X1<override>:float = external {}

            Y1<override>:float = external {}

        # `EaseInOut` animations are similar to `Ease` but the start and end animation speed is symmetric.
        ease_in_out_cubic_bezier_easing_function<native><public> := class<final><concrete><computes>(cubic_bezier_easing_function):
            X0<override>:float = external {}

            Y0<override>:float = external {}

            X1<override>:float = external {}

            Y1<override>:float = external {}

        # Controls how the animation plays back.
        keyframed_movement_playback_mode<native><public> := class<abstract><computes><epic_internal>:

        # Play once and stop.
        oneshot_keyframed_movement_playback_mode<native><public> := class<final><concrete><computes>(keyframed_movement_playback_mode):

        # Play once and repeat indefinitely.
        loop_keyframed_movement_playback_mode<native><public> := class<final><concrete><computes>(keyframed_movement_playback_mode):

        # Play continuously reversing direction at each end.
        pingpong_keyframed_movement_playback_mode<native><public> := class<final><concrete><computes>(keyframed_movement_playback_mode):

        # Represents a change in pose and scale over a duration.
        keyframed_movement_delta<native><public> := class<final><concrete>:
            @editable
            # Represents a change in the transform relative to the previous keyframe or initial animation position. Translation and Scale are interpreted additively.
            Transform<native><public>:(/Verse.org/SpatialMath:)transform = external {}

            @editable_number(float) {MinValue := option {0.000000}}
            # Duration of this keyframe in seconds.
            Duration<native><public>:float = external {}

            @editable
            # Easing function to use for playback.
            (/Verse.org/SceneGraph/KeyframedMovement/keyframed_movement_delta:)Easing<native><public>:easing_function = external {}

        # Provides teleportation and simple keyframe-based animation for an entity. Animations play back in the Pre-Physics tick phase. When animating an entity with a parent_constraint, animation will be relative to the parent entity.
        keyframed_movement_component<native><public> := class<final><final_super>(component):
            # Pause movement. Subsequently calling Play() will resume from the point in the animation when it was paused.
            Pause<native><public>():void

            # Begin or resume playback.
            Play<native><public>():void

            # Stop and reset transform to the initial state. Subsequently calling Play() will begin the animation anew.
            Stop<public>():void = external {}

            # Stop and reset transform to the initial state. Subsequently calling Play() will begin the animation anew.
            Stop<native><public>(BlendOutTime:float):void

            # Get the event that fires when the animation is Stopped.
            StoppedEvent<native><public>:listenable(tuple()) = external {}

            # Get the event that fires when the animation begins or resumes Playing.
            PlayedEvent<native><public>:listenable(tuple()) = external {}

            # Get the event that fires when the animation is Paused.
            PausedEvent<native><public>:listenable(tuple()) = external {}

            # Is the animation currently playing?
            IsPlaying<native><public>()<decides><reads>:void

            # Is the animation paused?
            IsPaused<native><public>()<decides><reads>:void

            # Gets the duration in seconds this keyframed movement will take. Fails if a fixed duration is not known (ex: looping animations).
            var<private> Duration<native><public>:?float = external {}

            # Get the event that fires when the animations ends, failing if the animation is of infinite duration
            FinishedEvent<native><public>:listenable(tuple()) = external {}

            # Stop any ongoing animation, sets the animation path and rebases it relative to the actor's current transform. Does not start playing until you call Play().
            SetKeyframes<native><public>(RelativeKeyframes:[]keyframed_movement_delta, PlaybackMode:keyframed_movement_playback_mode):void

            # Is there a valid set of playable keyframes?
            HasValidAnimation<native><public>()<decides><reads>:void

            # Signaled when any keyframe is reached. (Keyframe:int, IsReversed:logic).
            KeyframeReachedEvent<native><public>:listenable(tuple(int, logic)) = external {}

    # Base class for light components in the SceneGraph.
    # 
    # Dependencies:
    #   * `transform_component` on the entity positions the light.
    # 
    # Examples of components implementing `light_component`:
    #   * `directional_light_component`
    #   * `capsule_light_component`
    #   * `sphere_light_component`
    #   * `rect_light_component`
    #   * `spot_light_component`
    light_component<native><public> := class<abstract><final_super><epic_internal>(component, enableable):
        # Whether the light should cast any shadows.
        var CastShadows<public>:logic = external {}

        # Set the filter color of the light. This acts as a colored filter in front of the light source. Note that this can change the light's effective intensity. In normalized range 0-1.
        var ColorFilter<public>:color = external {}

        # Multiplier on specular highlights. Can be used to artistically remove highlights mimicking polarizing filters or photo touch up. Any value besides 1.0 is not physical. 0.0 means no specular contribution from this light.
        var SpecularScale<public>:float = external {}

        # Multiplier on diffuse lighting. Any value besides 1.0 is not physical. 0.0 means no diffuse contribution from this light.
        var DiffuseScale<public>:float = external {}

        # Enables rendering of this light.
        Enable<native><override>():void

        # Disables rendering of this light.
        Disable<native><override>():void

        # Succeeds if the component is enabled, fails if it's disabled.
        IsEnabled<native><override>()<transacts><decides>:void

    # Used to render a `mesh` at the location of this entity. A mesh is a set of polygons that can be used to represent shapes in the world such as:
    #   * foliage and terrain decorations
    #   * movers (for example, doors and lifts)
    #   * procedurally created buildings
    # 
    # Dependencies:
    #   * `transform_component` on the entity positions the mesh.
    mesh_component<native><public> := class<final_super><epic_internal>(component, enableable):
        # Enables rendering of this mesh.
        Enable<native><override>():void

        # Disables rendering of this mesh.
        Disable<native><override>():void

        # Succeeds if the component is enabled, fails if it's disabled.
        IsEnabled<native><override>()<transacts><decides>:void

        # Enable/disable collision on this mesh. If enabled, meshes may collide in the physics simulation.
        var Collidable<public>:logic = external {}

        # Enable/disable spatial queries against this mesh. Disabling this field will also disable EntityEnteredEvent/EntityExitedEvent.
        var Queryable<public>:logic = external {}

        # Enable/disable visibility of this mesh.
        var Visible<public>:logic = external {}

        # When enabled, this mesh's collision can contribute to AI navigation. Still requires collision that blocks pawns. Use with care: NPCs will not route around meshes that do not affect navigation. Server-authoritative: this value is not replicated.
        var CanAffectNavigation<public>:logic = external {}

        # Triggered at the beginning of each tick when another entity first overlaps this entity.
        EntityEnteredEvent<native><public>:listenable(entity) = external {}

        # Triggered at the beginning of each tick when another entity is no longer overlapping this entity
        EntityExitedEvent<native><public>:listenable(entity) = external {}

    @available {MinUploadedAtFNVersion := 4300}
    # Refers to the mesh_component and optional mesh_part at one end of a sweep_hit, overlap_hit or collision_hit, without granting access to them.
    mesh_part_handle<public> := class<computes><final><epic_internal>(component_handle(mesh_component)):

    @available {MinUploadedAtFNVersion := 4400}
    # A component that lets its entity be occupied by one other entity, and possessed by that occupant's agent.
    occupancy_component<native><public> := class<final_super>(possessable_component, enableable):
        # Enable this, allowing it to be occupied.
        Enable<native><override>():void

        # Disable this. A disabled occupancy_component cannot be occupied; an existing occupant is left alone.
        Disable<native><override>():void

        # Succeeds if this is enabled, fails if it's disabled.
        IsEnabled<native><override>()<transacts><decides>:void

        # The entity currently occupying this component.
        var<private> Occupant<native><final><public>:?entity = external {}

        # Clear the occupant. No-op when unoccupied.
        Vacate<final><public>()<transacts>:void = external {}

        # Occupies this with NewOccupant. Fails if this this component is disabled, already occupied.
        Occupy<final><public>(NewOccupant:entity)<transacts><decides>:void = external {}

        # Reports whether this component can be occupied, i.e. not disabled or already occupied.
        CanOccupy<public>(NewOccupant:entity)<decides><reads>:void = external {}

        # Fires when an occupant takes this. Payload is (this component, the occupant entity).
        OccupiedEvent<native><final><public>:listenable(tuple(occupancy_component, entity)) = external {}

        # Fires when an occupant leaves. Payload is (this component, the former occupant entity).
        VacatedEvent<native><final><public>:listenable(tuple(occupancy_component, entity)) = external {}

    # Used to spawn a `particle_system` at the location of this entity. The `particle_system` will simulate while the `particle_system_component` is in the scene.
    # 
    # Dependencies:
    #   * `transform_component` on the entity positions the `particle_system`.
    particle_system_component<native><public> := class<final_super><epic_internal>(component, enableable):
        # Enables the simulation and rendering of this `particle_system`.
        Enable<override><native>():void

        # Disables the simulation and rendering of this `particle_system`.
        Disable<override><native>():void

        # Succeeds if the component is enabled, fails if it’s disabled.
        IsEnabled<override><native>()<transacts><decides>:void

        @editable
        # Controls if the `particle_system_component` should start enabled.
        var<private> Enabled<native><public>:logic = external {}

        Play<native><public>():void

        Stop<native><public>():void

        @editable
        # Controls if the `particle_system_component` should play the simulation automatically when added to the scene, or when enabled from a disabled state.
        var<private> AutoPlay<native><public>:logic = external {}

    # Find all objects in the scene that currently overlap this entity.
    (Entity:entity).FindOverlapHits<public>()<transacts>:generator(overlap_hit) = external {}

    # Find all objects in the scene that would overlap this entity if it were placed at GlobalTransform.
    (Entity:entity).FindOverlapHits<public>(GlobalTransform:(/Verse.org/SpatialMath:)transform)<transacts>:generator(overlap_hit) = external {}

    # Find all objects in the scene that would overlap Volume if they were placed at GlobalTransform. NOTE: This entity defines the context(scene) for the query but does not otherwise take part in the sweep.
    (Entity:entity).FindOverlapHits<public>(GlobalTransform:(/Verse.org/SpatialMath:)transform, Volume:collision_volume)<transacts>:generator(overlap_hit) = external {}

    # Find objects in the scene that would intersect this entity if it were swept from its location along the Displacement vector. Returns the first object interacting as collision_interaction.Block, and all objects interacting as collision_interaction.Overlap encountered before the first block. Hits are sorted by hit distance, so the blocking hit will be last.
    (Entity:entity).FindSweepHits<public>(Displacement:(/Verse.org/SpatialMath:)vector3)<transacts>:generator(sweep_hit) = external {}

    # Find objects in the scene that would intersect this entity if it were swept from GlobalTransform along the Displacement vector. Returns the first object interacting as collision_interaction.Block, and all objects interacting as collision_interaction.Overlap encountered before the first block. Hits are sorted by hit distance, so the blocking hit will be last.
    (Entity:entity).FindSweepHits<public>(Displacement:(/Verse.org/SpatialMath:)vector3, StartGlobalTransform:(/Verse.org/SpatialMath:)transform)<transacts>:generator(sweep_hit) = external {}

    # Find all objects in the scene that would intersect Volume if they were swept from GlobalTransform along the Displacement vector Hits are sorted by hit distance. NOTE: This entity defines the context(scene) for the query but does not otherwise take part in the sweep.
    (Entity:entity).FindSweepHits<public>(Displacement:(/Verse.org/SpatialMath:)vector3, StartGlobalTransform:(/Verse.org/SpatialMath:)transform, Volume:collision_volume)<transacts>:generator(sweep_hit) = external {}

    # Marks an entity that can be possessed by an agent.
    possessable_component<native><public> := class<final_super><epic_internal>(component):
        # Which agent is this entity currently possessed by.
        var<private> Agent<native><final><public>:?agent = external {}

        OnEndSimulation<override>():void = external {}

    # All entities possessed by this agent.
    (InAgent:agent).GetPossessedEntities<public>()<reads>:[]possessable_component = external {}

    # Checks if an entity is possessed.
    (InAgent:agent).IsEntityPossessed<public>(PossessableComponent:possessable_component)<decides><reads>:void = external {}

    @available {MinUploadedAtFNVersion := 3800}
    # Assign the players that this entity will be presented to. False = presentable to everyone, array = presentable to no one.
    (Entity:entity).SetPresentableToPlayers<native><public>(Players:?[]player):void

    @available {MinUploadedAtFNVersion := 3800}
    # Get the players that this entity is currently be presented to. False = presentable to everyone, array = presentable to no one.
    (Entity:entity).GetPresentableToPlayers<native><public>()<transacts>:?[]player

    # A `rect_light_component` emits light into the scene from a rectangular plane with a specified width and height. You can use these
    # to simulate any kind of light sources that have rectangular areas, such as televisions or monitor screens, overhead lighting
    # fixtures, or wall sconces.
    rect_light_component<native><public> := class<final>(light_component):
        # Set the visible light intensity emitted in SI unit Candela.
        # Specified before ColorFilter (which multiplies each color component after the intensity calculation and can change the effective intensity of the light).
        var Intensity<public>:float = external {}

        # The bounds of the light's visible influence, in centimeters. This clamping of the light's influence is not physically correct but very important for performance,
        # larger lights cost more. The light falloff is based on Inverse Square law. Towards the tail end of the AttenuationRadius,
        # there is an additional smoothing factor to fade out the light contribution to 0 to avoid a hard cutoff.
        var AttenuationRadius<public>:?float = external {}

        # The width of the light source rect, in centimeters. Note that light source shapes which intersect shadow casting geometry can cause shadowing artifacts.
        var SourceWidth<public>:float = external {}

        # The height of the light source rect, in centimeters. Note that light source's shapes which intersect shadow casting geometry can cause shadowing artifacts.
        var SourceHeight<public>:float = external {}

        # The angle of the barn door in degrees attached to the light source rect. Clamped between 0.0 and 90.0 degrees.
        var BarnDoorAngleDegrees<public>:float = external {}

        # The length of the barn door attached to the light source rect, in centimeters.
        var BarnDoorLength<public>:float = external {}

    sound_component<native><public> := class<abstract><final_super><epic_internal>(component, enableable):
        @editable
        var<private> AutoPlay<native><public>:logic = external {}

        # Play the sound asset
        Play<native><public>():void

        # Stop the sound asset
        Stop<native><public>():void

        # Enable the sound component.
        Enable<override><native>():void

        # Disable the sound component.
        Disable<override><native>():void

        # Succeeds if the sound component is enabled, fails if it is disabled.
        IsEnabled<override><native>()<transacts><decides>:void

        @editable
        var<private> Enabled<native><public>:logic = external {}

    # A `sphere_light_component` emits light in all directions into the scene from a spherical source shape with a specified radius. A radius of 0 makes it a point light. You can use these
    # to simulate any kind of light sources that emit in all directions, such as a light bulb.
    sphere_light_component<native><public> := class<final>(light_component):
        # Set the visible light intensity emitted in SI unit Candela.
        # Specified before ColorFilter (which multiplies each color component after the intensity calculation and can change the effective intensity of the light).
        var Intensity<public>:float = external {}

        # The bounds of the light's visible influence, in centimeters. This clamping of the light's influence is not physically correct but very important for performance,
        # larger lights cost more. The light falloff is based on Inverse Square law. Towards the tail end of the AttenuationRadius,
        # there is an additional smoothing factor to fade out the light contribution to 0 to avoid a hard cutoff.
        var AttenuationRadius<public>:?float = external {}

        # Radius of the source shape, in centimeters. Note that light shapes which intersect shadow casting geometry can cause shadowing artifacts.
        var SourceRadius<public>:float = external {}

    # A `spot_light_component` emits light from a single point in a cone shape. The shape of the light is defined by two cones: the `InnerConeAngleDegrees`
    # and `OuterConeAngleDegrees`. Within the `InnerConeAngleDegrees` the light achieves full brightness. As you go from the extent of the inner radius to the
    # extents of the `OuterConeAngleDegrees` a falloff takes place, creating a penumbra, or softening around the `spot_light_component`'s disc of
    # illumination. The Radius of the light defines the length of the cones. More simply, this will work like a flash light or stage can light.
    spot_light_component<native><public> := class<final>(light_component):
        # Set the visible light intensity emitted in SI unit Candela.
        # Specified before ColorFilter (which multiplies each color component after the intensity calculation and can change the effective intensity of the light).
        var Intensity<public>:float = external {}

        # The bounds of the light's visible influence, in centimeters. This clamping of the light's influence is not physically correct but very important for performance,
        # larger lights cost more. The light falloff is based on Inverse Square law. Towards the tail end of the AttenuationRadius,
        # there is an additional smoothing factor to fade out the light contribution to 0 to avoid a hard cutoff.
        var AttenuationRadius<public>:?float = external {}

        # Radius of the source shape, in centimeters. Note that light shapes which intersect shadow casting geometry can cause shadowing artifacts.
        var SourceRadius<public>:float = external {}

        # The light's inner cone shaped angle in degrees. Clamped between 0.0 and 80.0.
        var InnerConeAngleDegrees<public>:float = external {}

        # The light's outer cone shaped angle in degrees. Clamped between 1.0 and 80.0.
        var OuterConeAngleDegrees<public>:float = external {}

    @experimental
    # A range with a minimum and maximum value. For a value to fall inside of this range, the min value must be less than or equal to the max value.
    float_range<native><public> := struct<concrete>:
        Minimum<native><public>:float = external {}

        @editable
        Maximum<native><public>:float = external {}

# Verse path: /Verse.org
# Module import path: /Verse.org/Assets
Assets<public> := module:
    using {/Verse.org/Simulation}
    @predicts_compatible
    animation_sequence<native><public> := class<computes><final><epic_internal>:

    @predicts_compatible
    material<native><public> := class<epic_internal>:

    @predicts_compatible
    particle_system<native><public> := class<computes><final><epic_internal>:

    @predicts_compatible
    mesh<native><public> := class<computes><epic_internal>:

    @predicts_compatible
    sound_wave<native><public> := class<computes><final><epic_internal>:

    @predicts_compatible
    texture<native><public> := class<computes><final><epic_internal>:

    input_action<native><public>(t:type) := class<allocates><unique><computes><epic_internal>:
        (/Verse.org/Assets/input_action:)Assets_input_action_Variance<private>():tuple(t) = external {}

    @predicts_compatible
    input_mapping<native><public> := class<computes><epic_internal>:

    # Interface that provides an icon.
    has_icon<native><public> := interface:
        @editable
        # A texture used as the 2D visual representation of this entity (e.g. an icon or portrait).
        var Icon<public>:texture


# Verse path: /Verse.org
# Module import path: /Verse.org/Simulation
Simulation<public> := module:
    using {/Verse.org/Native}
    # Type for which there is a single instance per round.  Use `GetSession` to get the current round's `session` instance. May be used with `weak_map` to implement global variables.
    # Note: may be changed in a future release to a single instance per game. Round-local behavior should not be relied upon.
    session<native><public> := class<unique><module_scoped_var_weak_map_key><epic_internal>:

    # Returns the `session` corresponding to the current round.  The result can be used with `weak_map` to implement global variables.
    # Note: may be changed in a future release to return a single instance per game. Round-local behavior should not be relied upon.
    GetSession<native><public>()<reads>:session

    # Specifies what type of environment the current session is in.
    session_environment<native><public> := enum:
        # The current session is in an Edit environment for an experience, such as a session started within UEFN.
        Edit
        # The current session is in a Private environment for an experience, such as a playtest.
        Private
        # The current session is in a Live environment for an experience.
        Live

    @available {MinUploadedAtFNVersion := 3800}
    (Session:session).Environment<native><public>()<transacts>:session_environment

    # Waits specified number of seconds and then resumes. If `Seconds` = 0.0 then it waits until next tick/frame/update. If `Seconds` = Inf then it waits forever and only calls back if canceled - such as via `race`. If `Seconds` < 0.0 then it completes immediately and does not yield to other aysnc expressions.
    # Waiting until the next update (0.0) is especially useful in a loop of a coroutine that needs to do some work every update and this yields to other coroutines so that it doesn't hog a processor's resources.
    # Waiting forever (Inf) will have any expression that follows never be evaluated. Occasionally it is desireable to have a task never complete such as the last expression in a `race` subtask where the task must never win the race though it still may be canceled earlier.
    # Immediately completing (less than 0) is useful when you want programmatic control over whether an expression yields or not.
    Sleep<native><public>(Seconds:float)<suspends>:void

    # Get the seconds that have elapsed since the world began simulating
    GetSimulationElapsedTime<native><public>()<transacts>:float

    team<native><public> := class<unique><epic_internal>:

    # Verse path: /Verse.org/Simulation
    # Module import path: /Verse.org/Simulation/Tags
    Tags<public> := module:
        using {/Verse.org/Native}
        # An interface representing a mutable collection of tags.
        has_tags<native><public> := interface<epic_internal>:
            # Adds a `tag` instance to this container. Returns a `tag_key` that is uniquely associated with the added instance.
            AddTag<native_callable><public>(Tag:tag)<transacts>:tag_key

            # Removes the tag instance associated with the `tag_key`, succeeds if an instance was removed, fails otherwise.
            RemoveTag<native_callable><public>(Key:tag_key)<transacts><decides>:void

            # Removes all tag instances of type `tag_type`, succeeds if at least one instance was removed, fails otherwise.
            RemoveAllTags<native_callable><public>(tag_type:castable_subtype(tag))<transacts><decides>:void

            # Removes all tag instances that are not of type `tag_type`, succeeds if at least one instance was removed, fails otherwise.
            RemoveAllTagsExcept<native_callable><public>(tag_type:castable_subtype(tag))<transacts><decides>:void

            # Removes all tag instances that are not of any of the types in `tag_types`, succeeds if at least one instance was removed, fails otherwise.
            RemoveAllTagsExcept<native_callable><public>(tag_types:[]castable_subtype(tag))<transacts><decides>:void

            # Succeeds if at least one tag of type `tag_type` is found in this container, fails otherwise.
            ContainsTag<native_callable><public>(tag_type:castable_subtype(tag))<decides><reads>:void

            # Fails if at least one type in `tag_types` cannot be found in this container, succeeds otherwise. Note that this means that if `tag_types` is empty this call succeeds.
            ContainsAllTags<native_callable><public>(tag_types:[]castable_subtype(tag))<decides><reads>:void

            # Succeeds if at least of the types in `tag_types` is found in this container, fails otherwise. Note that this means that if `tag_types` is empty this call fails.
            ContainsAnyTag<native_callable><public>(tag_types:[]castable_subtype(tag))<decides><reads>:void

        # A base type used for tagging objects in order to hierarchically evaluate an objects classification.
        tag<native><public> := class<abstract><castable>:

        @import_as("/*.FVerseTagKey")
        # A `tag_key` is the return value from adding a `tag` to a container implementing the `has_tags` interface, and is used to selectively remove such an instance from the same container.
        tag_key<native><public> := struct<uht_comparable><internal>:

        tag_search_sort_type<native><public> := enum:
            Unsorted
            Sorted

        @deprecated {Message := "`tag_search_criteria` is part of the old tag API. Use `FindCreativeObjectsWithTag` with a `tag` type instead."}
        # Advanced tag search criteria
        tag_search_criteria<native><public> := class:
            # Tags required to be on the object.
            RequiredTags<native><public>:[]tag = external {}

            # Tags that are used if no required tags are specified. These are treated as if any of them will do.
            PreferredTags<native><public>:[]tag = external {}

            # Tags that may NOT be on the object. All items with these tags are excluded from the search.
            ExclusionTags<native><public>:[]tag = external {}

            # Flag to request sorting the results by tag.
            SortType<native><public>:tag_search_sort_type = external {}

        @deprecated {Message := "`tag_view` is part of the old tag API. Use the `has_tags` interface instead."}
        # A queryable collection of tags.
        tag_view<native><public> := interface<epic_internal>:
            # Determine if TagToCheck is present in this container, also checking against parent tags {"A.1"}.Has("A") will return True, {"A"}.Has("A.1") will return False If TagToCheck is not Valid it will always return False.
            Has<public>(TagToCheck:tag)<decides><reads>:void

            # Checks if this container contains ANY of the tags in the specified container, also checks against parent tags {"A.1"}.HasAny({"A","B"}) will return True, {"A"}.HasAny({"A.1","B"}) will return False If InTags is empty/invalid it will always return False.
            HasAny<public>(InTags:[]tag)<decides><reads>:void

            # Checks if this container contains ALL of the tags in the specified container, also checks against parent tags {"A.1","B.1"}.HasAll({"A","B"}) will return True, {"A","B"}.HasAll({"A.1","B.1"}) will return False If InTags is empty/invalid it will always return True, because there were no failed checks.
            HasAll<public>(InTags:[]tag)<decides><reads>:void

    using {/Verse.org/SceneGraph}
    agent<native><public> := class<unique><epic_internal>(entity):

    (/Verse.org/Simulation:)MakeLocalizableValue<epic_internal>(Agent:agent):localizable_agent = external {}

    player<native><public> := class<unique><persistent><module_scoped_var_weak_map_key><epic_internal>(agent):
        # Succeeds when this `player` may be used as a module-scoped `var` `weak_map` key. This coincides with the corresponding player having joined the game and not yet left. Using a `player` as a module-scope `var` `weak_map` key when this method fails results in a runtime error.
        IsActive<native><public>()<decides><reads>:void


    @attribscope_class
    @attribscope_struct
    @attribscope_data
    @customattribhandler
    editable<public> := class<computes>(attribute):
        # The tooltip displayed in the editor.
        ToolTip<public>:message = external {}

        # The categories displayed in the editor.
        Categories<public>:[]message = external {}

    @attribscope_class
    @attribscope_struct
    @attribscope_data
    @customattribhandler
    editable_text_box<public> := class<final><computes>(editable):
        # True if the editor text box should support multiple lines.
        MultiLine<public>:logic = external {}

        # The maximum length of the text.
        MaxLength<public>:int = external {}

    @attribscope_class
    @attribscope_struct
    @attribscope_data
    @customattribhandler
    editable_slider<public>(t:type) := class<final><computes>(editable):
        (/Verse.org/Simulation/editable_slider:)Simulation_editable_slider_Variance<private>():tuple(t, t, t, t) = external {}

        # The minimum value of the editor slider.
        MinValue<public>:?t = external {}

        # The maximum value of the editor slider.
        MaxValue<public>:?t = external {}

        # The amount the slider moves for each step.
        SliderDelta<public>:?t = external {}

        # Used to scale a slider exponentially. Common values are found within the range of 1-20.
        SliderExponent<public>:?t = external {}

        # Used to change how sensitive the field value is when moving the slider via mouse cursor.
        MouseLinearDeltaSensitivity<public>:float = external {}

        MouseShiftMovePixelPerDelta<public>:float = external {}

    @attribscope_class
    @attribscope_struct
    @attribscope_data
    @customattribhandler
    editable_number<public>(t:type) := class<final><computes>(editable):
        (/Verse.org/Simulation/editable_number:)Simulation_editable_number_Variance<private>():tuple(t, t, t) = external {}

        # The minimum value the editor allows.
        MinValue<public>:?t = external {}

        # The maximum value the editor allows.
        MaxValue<public>:?t = external {}

        # Snap the spinbox to the nearest delta.
        SpinBoxDelta<public>:?t = external {}

    @attribscope_class
    @attribscope_struct
    @attribscope_data
    @customattribhandler
    editable_vector_slider<public>(t:type) := class<final><computes>(editable):
        (/Verse.org/Simulation/editable_vector_slider:)Simulation_editable_vector_slider_Variance<private>():tuple(t, t, t, t) = external {}

        # Show the button that allows locking the vector aspect ratio.
        ShowPreserveRatio<public>:logic = external {}

        # Show the button that allows normalizing the vector.
        ShowNormalize<public>:logic = external {}

        # The minimum value allowed for each vector element.
        MinComponentValue<public>:?t = external {}

        # The maximum value allowed for each vector element.
        MaxComponentValue<public>:?t = external {}

        # The amount the slider moves for each step.
        SliderDelta<public>:?t = external {}

        # Used to scale a slider exponentially. Common values are found within the range of 1-20.
        SliderExponent<public>:?t = external {}

        # Used to change how sensitive the field value is when moving the slider via mouse cursor.
        MouseLinearDeltaSensitivity<public>:float = external {}

        MouseShiftMovePixelPerDelta<public>:float = external {}

    @attribscope_class
    @attribscope_struct
    @attribscope_data
    @customattribhandler
    editable_vector_number<public>(t:type) := class<final><computes>(editable):
        (/Verse.org/Simulation/editable_vector_number:)Simulation_editable_vector_number_Variance<private>():tuple(t, t, t) = external {}

        # Show the button that allows locking the vector aspect ratio.
        ShowPreserveRatio<public>:logic = external {}

        # Show the button that allows normalizing the vector.
        ShowNormalize<public>:logic = external {}

        # The minimum value allowed for each vector element.
        MinComponentValue<public>:?t = external {}

        # The maximum value allowed for each vector element.
        MaxComponentValue<public>:?t = external {}

        # Snap the spinbox to the nearest delta.
        SpinBoxDelta<public>:?t = external {}

    @attribscope_class
    @attribscope_struct
    @attribscope_data
    @customattribhandler
    editable_container<public> := class<final><computes>(editable):
        # If true, allows reordering of the container elements in the editor.
        AllowReordering<public>:logic = external {}


# Verse path: /Verse.org
# Module import path: /Verse.org/Predicts
Predicts<public> := module:
    PredictsServerRegisterObject<native><epic_internal>(__dupe___unnamed_parameter_0:any)<transacts>:any

    PredictsIsRunningOnServer<native><epic_internal>()<transacts><decides><predicts>:void

# Verse path: /Verse.org
# Module import path: /Verse.org/Native
Native<public> := module:
    @attribscope_class
    ignore_constructor_access_specifier<epic_internal> := class<computes>(attribute):

    @attribscope_class
    @attribscope_struct
    @attribscope_enum
    @attribscope_interface
    @attribscope_module
    import_as_attribute<epic_internal> := class<computes><internal>(attribute):

    import_as<constructor><epic_internal>(ImportName:string)<computes>:import_as_attribute = external {}

# Module import path: /Verse.org/Concurrency
Concurrency<public> := module:
    using {/Verse.org/Native}
    # A parametric interface implemented by events with a `payload` that can be waited on. Matched with `signalable.`
    awaitable<public>(payload:type) := interface:
        (/Verse.org/Concurrency/awaitable:)Concurrency_awaitable_Variance<private>():tuple(payload) = external {}

        # Suspends the current task until resumed by a matching call to `signalable.Signal`. Returns the event `payload`.
        Await<public>()<suspends>:payload

    awaitable<public>() := awaitable(void)

    task<native><public>(t:type) := class<abstract><final>(awaitable(t)):
        @available {MinUploadedAtFNVersion := 4210}
        (/Verse.org/Concurrency/task:)Concurrency_task_Variance_Inherited<private>():tuple(t) = external {}

        (/Verse.org/Concurrency/task:)Concurrency_task_Variance<private>():tuple(t) = external {}

        Await<native><override>()<suspends>:t

# Module import path: /Verse.org/Diagnostics
Diagnostics<public> := module:
    @attribscope_class
    @attribscope_struct
    @attribscope_data
    @attribscope_function
    @attribscope_interface
    export_metadata<epic_internal> := class<computes>(attribute):
        Category<public>:string

        Key<public>:string

        Value<public>:string

# Verse path: /Verse.org
# Module import path: /Verse.org/Verse
Verse<public> := module:
    using {/Verse.org/Concurrency}
    using {/Verse.org/Native}
    # Makes a flattened `array` by concatenating the elements of `Arrays`.
    Concatenate<public>(Arrays:[][]t where t:type)<computes>:[]t = external {}

    # Makes an `array` containing `Input`'s elements from `StartIndex` to `StopIndex-1`.
    # Fails unless `0 <= StartIndex <= StopIndex <= Input.Length`.
    (Input:[]t where t:type).Slice<public>(StartIndex:int, StopIndex:int)<computes><decides>:[]t = external {}

    # Makes an `array` containing `Input`'s elements from `StartIndex` to `Input.Length-1`.
    # Succeeds if `0 <= StartIndex <= Input.Length`.
    (Input:[]t where t:type).Slice<public>(StartIndex:int)<computes><decides>:[]t = external {}

    # Makes an `array` by inserting `ElementsToInsert` into `Input` such that the first element of `ElementsToInsert` is at `InsertionIndex`.
    (Input:[]t where t:type).Insert<public>(InsertionIndex:int, ElementsToInsert:[]t)<computes><decides>:[]t = external {}

    # Makes an `array` by removing the element at `IndexToRemove` from `Input`.
    # Succeeds if `0 <= IndexToRemove <= Input.Length-1`.
    (Input:[]t where t:type).RemoveElement<public>(IndexToRemove:int)<computes><decides>:[]t = external {}

    # Makes an `array` by removing the element at the lowest index that equals `ElementToRemove` from `Input`.
    # Fails if `Input` did not contain any instances of `ElementToRemove`.
    (Input:[]t where t:subtype(comparable)).RemoveFirstElement<public>(ElementToRemove:t)<computes><decides>:[]t = external {}

    # Makes an `array` by removing all elements that equal `ElementToRemove` from `Input`.
    (Input:[]t where t:subtype(comparable)).RemoveAllElements<public>(ElementToRemove:t)<computes>:[]t = external {}

    # Makes an `array` by replacing the element at `IndexToReplace` with `ElementToReplaceWith` in `Input`.
    # Succeeds if `0 <= IndexToReplace <= Input.Length-1`.
    (Input:[]t where t:type).ReplaceElement<public>(IndexToReplace:int, ElementToReplaceWith:t)<computes><decides>:[]t = external {}

    # Makes an `array` by replacing the element at the lowest index that equals `ElementToReplace` with `ElementToReplaceWith` in `Input`.
    # Fails if `Input` did not contain any instances of `ElementToReplace`.
    (Input:[]t where t:subtype(comparable)).ReplaceFirstElement<public>(ElementToReplace:t, ElementToReplaceWith:t)<computes><decides>:[]t = external {}

    # Makes an `array` by replacing all elements that equal `ElementToReplace` with `ElementToReplaceWith` in `Input`.
    (Input:[]t where t:subtype(comparable)).ReplaceAllElements<public>(ElementToReplace:t, ElementToReplaceWith:t)<computes>:[]t = external {}

    # Makes an `array` by replacing all ranges of elements that equal `ElementsToReplace` with `Replacement` in `Input`.
    # When there are multiple overlapping instances of `ElementsToReplace` in `Input`, only the position with the lowest index is replaced.
    (Input:[]t where t:subtype(comparable)).ReplaceAll<public>(ElementsToReplace:[]t, Replacement:[]t)<transacts>:[]t = external {}

    # Makes an `array` by removing `Input`'s elements from `StartIndex` to `StopIndex-1`.
    # Succeeds if `0 <= StartIndex <= StopIndex <= Input.Length`.
    (Input:[]t where t:type).Remove<public>(StartIndex:int, StopIndex:int)<computes><decides>:[]t = external {}

    # Returns the first index whose element in `Input` equals `ElementToFind`.
    # Fails if ElementToFind does not exist in the array.
    (Input:[]t where t:subtype(comparable)).Find<public>(ElementToFind:t)<computes><decides>:int = external {}

    @available {MinUploadedAtFNVersion := 4300}
    # Returns the last element in `Input` if one exists.
    # Fails if `Input.Length = 0`.
    (Input:[]t where t:type).Last<public>()<computes><decides>:t = external {}

    @available {MinUploadedAtFNVersion := 4300}
    # Returns the element at the position `OffsetFromLast` before the last element of `Input`.
    # Fails if Input.Length <= OffsetFromLast, or if OffsetFromLast is negative.
    (Input:[]t where t:type).Last<public>(OffsetFromLast:int)<computes><decides>:t = external {}

    # Implemented by classes that allow users to cancel an operation. For example, calling `subscribable.Subscribe` with a callback returns a `cancelable` object. Calling `Cancel` on the return object unsubscribes the callback.
    cancelable<native><public> := interface:
        # Prevents any current or future work from completing.
        Cancel<native_callable><public>()<transacts>:void

    @experimental
    # A `classifiable_subset` is a container that holds a set of elements. A classifiable_subset can hold multiple elements of the same type.
    classifiable_subset<native><public>(element_type:type) := class<final><computes><internal>:
        (/Verse.org/Verse/classifiable_subset:)Verse_classifiable_subset_Variance<private>():tuple(element_type, element_type, element_type) = external {}

        # Temporary function for constraining variance correctly.
        CovarianceConstraint<protected>():?element_type = external {}

    @experimental
    # Constructs a `classifiable_subset` containing the `InElements`.
    MakeClassifiableSubset<native><public>(InElements:[]t where t:type)<converges>:classifiable_subset(t)

    @available {MinUploadedAtFNVersion := 3800}
    @experimental
    # Succeeds if `element_type` is present in `InSet`.
    (InSet:classifiable_subset(t) where t:castable_subtype(k), k:type).Contains<public>(element_type:castable_subtype(k))<decides><reads>:void = external {}

    @available {MinUploadedAtFNVersion := 3800}
    @experimental
    # Succeeds if all the `element_types` are present in `InSet`.
    (InSet:classifiable_subset(t) where t:castable_subtype(k), k:type).ContainsAll<public>(element_types:[]castable_subtype(k))<decides><reads>:void = external {}

    @available {MinUploadedAtFNVersion := 3800}
    @experimental
    # Succeeds if any of the `element_types` are present in `InSet`.
    (InSet:classifiable_subset(t) where t:castable_subtype(k), k:type).ContainsAny<public>(element_types:[]castable_subtype(k))<decides><reads>:void = external {}

    @experimental
    # Returns a new set that is the union of all elements in `InSetL` set and `InSetR`.
    operator'+'<native><public>((InSetL:classifiable_subset(t), InSetR:classifiable_subset(t)) where t:type)<transacts>:classifiable_subset(t)

    @available {MinUploadedAtFNVersion := 3800}
    @experimental
    # Returns a new set that contains all the elements in `InSet` that are of type `element_type`.
    (InSet:classifiable_subset(t) where t:castable_subtype(k), k:type).FilterByType<native><public>(element_type:castable_subtype(k))<transacts>:classifiable_subset(t)

    @available {MinUploadedAtFNVersion := 4300}
    # A clock is an object that represents a current time.
    clock<native><public> := interface<computes><epic_internal>:
        @available {MinUploadedAtFNVersion := 4300}
        # Get the current time from this clock
        GetSeconds<public>()<reads>:float

    @available {MinUploadedAtFNVersion := 4300}
    # Globally accessible clock object that returns the number of seconds  January 1, 1970 UTC, ignoring leap seconds.
    SecondsSinceEpochClock<public>:clock = external {}

    @predicts_compatible
    # An opaque diagnostic message that only shows up in diagnostic logs. The format of the diagnostic may change at any time without warning and may not be inspected by Verse code.
    diagnostic<native><public> := class<computes><epic_internal>:

    # Concatenates two diagnostic messages.
    operator'+'<public>(Lhs:diagnostic, Rhs:diagnostic)<computes>:diagnostic = external {}

    # Concatenates a diagnostic message with a normal string, yielding a diagnostic message.
    operator'+'<public>(Lhs:diagnostic, Rhs:string)<computes>:diagnostic = external {}

    # Concatenates a normal string with a diagnostic message, yielding a diagnostic message.
    operator'+'<public>(Lhs:string, Rhs:diagnostic)<computes>:diagnostic = external {}

    # Converts any Verse value into an opaque diagnostic message.
    ToDiagnostic<native><public>(Value:any)<reads>:diagnostic

    # Implemented by classes whose instances have limited lifetimes.
    disposable<native><public> := interface:
        # Cleans up this object.
        Dispose<public>():void

    @available {MinUploadedAtFNVersion := 4100}
    # Module import path: /Verse.org/Verse/Easing
    Easing<public> := module:
        using {/Verse.org/Native}
        @available {MinUploadedAtFNVersion := 4100}
        @experimental
        # Make a cubic bezier interpolation function.
        CubicBezier<native><public>(X1:float, Y1:float, X2:float, Y2:float)<converges>:type {_(:float)<reads>:float}

        @available {MinUploadedAtFNVersion := 4100}
        @experimental
        # Linear interpolation function. `Linear` animations move at a constant speed.
        Linear<native_callable><public>(Value:float)<reads>:float = external {}

        @available {MinUploadedAtFNVersion := 4100}
        @experimental
        # Ease interpolation function. `Ease` animations start slowly, speed up, then end slowly. The speed of the animation is slightly slower at the end than the start.
        Ease<native_callable><public>(Value:float)<reads>:float = external {}

        @available {MinUploadedAtFNVersion := 4100}
        @experimental
        # Ease-in interpolation function. `EaseIn` animations start slow, then speed up towards the end.
        EaseIn<native_callable><public>(Value:float)<reads>:float = external {}

        @available {MinUploadedAtFNVersion := 4100}
        @experimental
        # Ease-out interpolation function. `EaseOut` animations start fast, then slow down towards the end.
        EaseOut<native_callable><public>(Value:float)<reads>:float = external {}

        @available {MinUploadedAtFNVersion := 4100}
        @experimental
        # Ease-in-out interpolation function. `EaseInOut` animations are similar to `Ease` but the start and end animation speed is symmetric.
        EaseInOut<native_callable><public>(Value:float)<reads>:float = external {}

    # Implemented by classes whose instances can be enabled and disabled.
    enableable<native><public> := interface<public>:
        # Enable this object.
        Enable<public>():void

        # Disable this object.
        Disable<public>():void

        # Succeeds if the object is enabled, fails if it’s disabled.
        IsEnabled<public>()<transacts><decides>:void

    # Halts the Verse runtime with error `Message`.
    Err<native><public>(Message:string)<computes>:false

    # A *recurring*, successively signaled parametric `event` with a `payload` allowing a simple mechanism to coordinate between concurrent tasks.
    event<native><public>(t:type) := class(signalable(t), awaitable(t), @available {MinUploadedAtFNVersion := 4300} listenable(t)):
        @available {MinUploadedAtFNVersion := 4210}
        (/Verse.org/Verse/event:)Verse_event_Variance_Inherited<private>(:t):tuple(t, t, t) = external {}

        (/Verse.org/Verse/event:)Verse_event_Variance<private>(:t):tuple(t, t) = external {}

        # Suspends the current task until another task calls `Signal`.
        # If called during another invocation of `Signal`, the the task will still suspend and resume during the next call to `Signal`.
        Await<native><override>()<suspends>:t

        # Concurrently resumes the tasks that were suspended by `Await` calls before this call to `Signal`.
        # 
        # Tasks are resumed in the order they were suspended. Each task will perform as much work as it can until it encounters a blocking call, whereupon it will transfer control to the next suspended task.
        Signal<native><override>(Val:t):void

        @available {MinUploadedAtFNVersion := 4300}
        # Registers `Callback` to be invoked each time `Signal` is called.
        # Call `Cancel` on the returned `cancelable` to unregister `Callback`.
        Subscribe<native><override>(Callback:type {_(:t):void})<transacts>:cancelable

    # A *recurring*, successively signaled event allowing a simple mechanism to coordinate between concurrent tasks.
    event<public>() := event(tuple())

    # Returns the smallest `int` that is greater than or equal to `Val`.
    # Fails if `not IsFinite(Val)`.
    Ceil<native><public>(Val:float)<decides><reads>:int

    # Returns the largest `int` that is less than or equal to `Val`.
    # Fails if `not IsFinite(Val)`.
    Floor<native><public>(Val:float)<decides><reads>:int

    # Returns `Val` rounded to the nearest `int`. When the fractional part of `Val` is `0.5`, rounds to the nearest *even* `int` (per the IEEE-754 default rounding mode).
    # Fails if `not IsFinite(Val)`.
    Round<native><public>(Val:float)<decides><reads>:int

    # Returns the `int` that equals `Val` without the fractional part.
    # Fails if `not IsFinite(val)`.
    Int<native><public>(Val:float)<decides><reads>:int

    # Makes a `string` representation of `Val`.
    ToString<native><public>(Val:float)<reads>:string

    # Returns the number of seconds since January 1, 1970 UTC, ignoring leap seconds. I.e, this function implements Unix time. This function always returns the same value within the same transaction.
    GetSecondsSinceEpoch<native><public>()<reads>:float

    # Makes a printable `string` representation of `Val`.
    ToString<native><public>(Val:int)<computes>:string

    # Implemented by classes whose instances can become invalid at runtime.
    invalidatable<native><public> := interface(disposable):
        # Succeeds if this object is still valid.
        IsValid<public>()<transacts><decides>:void

    # A parametric interface combining `awaitable` and `subscribable`.
    listenable<native><public>(payload:type) := interface(awaitable(payload), subscribable(payload)):
        @available {MinUploadedAtFNVersion := 4210}
        (/Verse.org/Verse/listenable:)Verse_listenable_Variance_Inherited<private>():tuple(payload, payload, payload) = external {}

    # A parameterless interface combining `awaitable` and `subscribable`.
    listenable<public>() := listenable(tuple())

    # Used for message localization.
    locale<native><public> := struct<epic_internal>:

    @ignore_constructor_access_specifier
    # A localizable text message.
    message<native><public> := class<epic_internal>:

    # Makes a `string` by localizing `Message` based on the current `locale`.
    Localize<native><public>(Message:message)<reads>:string

    @available {MinUploadedAtFNVersion := 4100}
    # Makes a `message` by concatenating `Separator` between the elements of `Messages`.
    Join<native><public>(Messages:[]message, Separator:message)<transacts>:message

    localizable_value<native><epic_internal> := class:

    localizable_string<native><epic_internal> := class<internal>(localizable_value):

    MakeLocalizableValue<epic_internal>(V:string):localizable_string = external {}

    localizable_int<native><epic_internal> := class<internal>(localizable_value):

    MakeLocalizableValue<epic_internal>(V:int):localizable_int = external {}

    localizable_float<native><epic_internal> := class<internal>(localizable_value):

    MakeLocalizableValue<epic_internal>(V:float):localizable_float = external {}

    localizable_message<native><epic_internal> := class<internal>(localizable_value):

    MakeLocalizableValue<epic_internal>(V:message):localizable_message = external {}

    MakeMessageInternal<native><epic_internal>(K:string, D:string, S:[string]localizable_value)<converges>:message

    MakeMessageLiteral<native><epic_internal>(K:string, D:string)<converges>:message

    # Pi, the ratio of the circumference of a circle to its diameter.
    PiFloat<public>:float = external {}

    # Constrains the value of `Val` between `A` and `B`. Robustly handles different argument orderings.
    # Returns the median of `Val`, `A`, and `B`, such that comparisons with `NaN` operate as if `NaN > +Inf`.
    Clamp<public>(Val:float, A:float, B:float)<computes>:float = external {}

    @rtfm_always_open
    # Constrains the value of `Val` between `A` and `B`. Robustly handles different argument orderings.
    # Returns the median of `Val`, `A`, and `B`.
    Clamp<native><public>(Val:int, A:int, B:int)<computes>:int

    # Returns the minimum of `X` and `Y`.
    Min<public>(X:int, Y:int)<computes>:int = external {}

    # Returns the maximum of `X` and `Y`.
    Max<public>(X:int, Y:int)<computes>:int = external {}

    # Returns the minimum of `X` and `Y` unless either are `NaN`.
    # Returns `NaN` if either `X` or `Y` are `NaN`.
    Min<public>(X:float, Y:float)<computes>:float = external {}

    # Returns the maximum of `X` and `Y` unless either are `NaN`.
    # Returns `NaN` if either `X` or `Y` are `NaN`.
    Max<public>(X:float, Y:float)<computes>:float = external {}

    @vm_no_effect_token
    @rtfm_always_open
    # Returns the square root of `X` if `X >= 0.0`.
    # Returns `NaN` if `X < 0.0`.
    Sqrt<native><public>(X:float)<reads>:float

    @vm_no_effect_token
    @rtfm_always_open
    # Returns the sine of `X`, where `X` is interpreted as a value in radians, if `IsFinite[X]`.
    # Returns `NaN` if `not IsFinite[X]`.
    Sin<native><public>(X:float)<reads>:float

    @vm_no_effect_token
    @rtfm_always_open
    # Returns the cosine of `X`, where `X` is interpreted as a value in radians, if `IsFinite[X]`.
    # Returns `NaN` if `not IsFinite[X]`.
    Cos<native><public>(X:float)<reads>:float

    @vm_no_effect_token
    @rtfm_always_open
    # Returns the tangent of `X`, where `X` is interpreted as a value in radians, if `IsFinite[X]`.
    # Returns `NaN` if `not IsFinite[X]`.
    Tan<native><public>(X:float)<reads>:float

    @vm_no_effect_token
    @rtfm_always_open
    # Returns the inverse sine (arcsine) of `X` as a value in radians if `-1.0 <= X <= 1.0`.
    ArcSin<native><public>(X:float)<reads>:float

    @vm_no_effect_token
    @rtfm_always_open
    # Returns the inverse cosine (arccosine) of `X` as a value in radians if `-1.0 <= X <= 1.0`.
    ArcCos<native><public>(X:float)<reads>:float

    @vm_no_effect_token
    @rtfm_always_open
    # Returns the inverse tangent (arctangent) of `X` as a value in radians such that:`-PiFloat/2.0 <= ArcTan(x) <= PiFloat/2.0`.
    ArcTan<native><public>(X:float)<reads>:float

    @vm_no_effect_token
    @rtfm_always_open
    # Returns the angle in radians at the origin between a ray pointing to `(X, Y)` and the positive `X` axis such that `-PiFloat < ArcTan(Y, X) <= PiFloat`.
    # Returns `0.0` if `X=0.0 and Y=0.0`.
    ArcTan<native><public>(Y:float, X:float)<reads>:float

    @vm_no_effect_token
    @rtfm_always_open
    # Returns the hyperbolic sine of `X`.
    Sinh<native><public>(X:float)<reads>:float

    @vm_no_effect_token
    @rtfm_always_open
    # Returns the hyperbolic cosine of `X`.
    Cosh<native><public>(X:float)<reads>:float

    @vm_no_effect_token
    @rtfm_always_open
    # Returns the hyperbolic tangent of `X`.
    Tanh<native><public>(X:float)<reads>:float

    @vm_no_effect_token
    @rtfm_always_open
    # Returns the inverse hyperbolic sine of `X` if `IsFinite(X)`.
    ArSinh<native><public>(X:float)<reads>:float

    @vm_no_effect_token
    @rtfm_always_open
    # Returns the inverse hyperbolic cosine of `X` if `1.0 <= X`.
    ArCosh<native><public>(X:float)<reads>:float

    @vm_no_effect_token
    @rtfm_always_open
    # Returns the inverse hyperbolic tangent of `X` if `IsFinite(X)`.
    ArTanh<native><public>(X:float)<reads>:float

    @vm_no_effect_token
    @rtfm_always_open
    # Returns `A` to the power of `B`.
    Pow<native><public>(A:float, B:float)<reads>:float

    # Returns `X` if `X` is finite.
    # Fails if `X` is one of:`
    #  * `+Inf`
    #  * `-Inf`
    #  * `NaN`
    (X:float).IsFinite<public>()<computes><decides>:float = external {}

    @rtfm_always_open
    # Returns the quotient `X/Y` as defined by Euclidean division, i.e.:
    #  * `Quotient[X/Y] = Floor[X/Y]` when `Y > 0`
    #  * `Quotient[X/Y] = Ceil[X/Y]` when `Y < 0`
    #  * `Quotient[X/Y] * Y + Mod[X,Y] = X`
    # Fails if `Y = 0`.
    Quotient<native><public>(X:int, Y:int)<computes><decides>:int

    @rtfm_always_open
    # Returns the remainder of `X/Y` as defined by Euclidean division, i.e.:
    #  * `Mod[X,Y] = X - Quotient(X/Y)*Y`
    #  * `0 <= Mod[X,Y] < Abs(Y)`
    # Fails if `Y=0`.
    Mod<native><public>(X:int, Y:int)<computes><decides>:int

    @vm_no_effect_token
    @rtfm_always_open
    # Returns the natural exponent of `X`.
    Exp<native><public>(X:float)<reads>:float

    @vm_no_effect_token
    @rtfm_always_open
    # Returns the natural logarithm of `X`.
    Ln<native><public>(X:float)<reads>:float

    # Returns the base `B` logarithm of `X`.
    Log<public>(B:float, X:float)<reads>:float = external {}

    @vm_no_effect_token
    @rtfm_always_open
    # Used to linearly interpolate/extrapolate between `From` (when `Parameter = 0.0`) and `To` (when `Parameter = 1.0`). Expects that all arguments are finite.
    # Returns `From*(1 - Parameter) + To*Parameter`.
    Lerp<native><public>(From:float, To:float, Parameter:float)<reads>:float

    # Returns the sign of `Val`:
    #   * `1` if `Val > 0`
    #  * `0` if `Val = 0`
    #  * `-1` if `Val < 0`
    Sgn<public>(Val:int)<computes>:int = external {}

    # Returns the sign of `Val`:
    #  * `1.0` if `Val > 0.0`
    #  * `0.0` if `Val = 0.0`
    #  * `-1.0` if `Val < 0.0`
    #  * `NaN` if `Val = NaN`
    Sgn<public>(Val:float)<computes>:float = external {}

    # Succeeds if `Val` is within `AbsoluteTolerance` of `0.0`.
    (Val:float).IsAlmostZero<public>(AbsoluteTolerance:float)<computes><decides>:void = external {}

    # Succeeds if `Val1` and `Val2` are within `AbsoluteTolerance` of each other.
    IsAlmostEqual<public>(Val1:float, Val2:float, AbsoluteTolerance:float)<computes><decides>:void = external {}

    @available {MinUploadedAtFNVersion := 3800}
    # Implemented by classes that provide a result for an operation, which can fail or be successful
    result<native><public>(success_type:type, error_type:type) := interface<computes><internal>:
        (/Verse.org/Verse/result:)Verse_result_Variance<private>():tuple(success_type, error_type) = external {}

        # Returns the success data of the specified type.
        GetSuccess<native_callable><public>()<computes><decides>:success_type

        # Returns the error data of the specified type.
        GetError<native_callable><public>()<computes><decides>:error_type

    @available {MinUploadedAtFNVersion := 3800}
    MakeSuccess<public>(Result:success_type where success_type:type)<computes>:result(success_type, false) = external {}

    @available {MinUploadedAtFNVersion := 3800}
    MakeError<public>(Result:error_type where error_type:type)<computes>:result(false, error_type) = external {}

    # Implemented by classes whose instances can change visibility to be shown or hidden.
    showable<native><public> := interface:
        # Set this value to hide or show the class.
        var Show<public>:logic

    # A parametric interface implemented by events with a `payload` that can be signaled.
    # Can be used with `awaitable`, `subscribable`, or both (see: `listenable`).
    signalable<native><public>(payload:type) := interface:
        (/Verse.org/Verse/signalable:)Verse_signalable_Variance<private>(:payload):tuple() = external {}

        # Concurrently resumes the tasks waiting for this event in `awaitable.Await` and synchronously invokes any callbacks added to this event by `subscribable.Subscribe`.
        Signal<native_callable><public>(Val:payload):void

    # Makes a `string` by concatenating `Separator` between the elements of `Strings`.
    Join<native><public>(Strings:[]string, Separator:string)<computes>:string

    # Returns `String` without modification.
    ToString<public>(String:string)<computes>:string = external {}

    # Makes a `string` from `Character`.
    ToString<native><public>(Character:char)<computes>:string

    # A parametric interface implemented by events with a `payload` that can be subscribed to.
    # Matched with `signalable.`
    subscribable<native><public>(t:type) := interface:
        (/Verse.org/Verse/subscribable:)Verse_subscribable_Variance<private>():tuple(t) = external {}

        # Registers `Callback` to be invoked on matching calls to `signable.Signal`.
        # Returns an unsubscriber object. Call `cancelable.Cancel` on the unsubscriber to unregister `Callback`.
        Subscribe<public>(Callback:type {_(:t):void})<transacts>:cancelable

    # A parameterless interface implemented by events that can be subscribed to.
    subscribable<public>() := subscribable(tuple())

    @available {MinUploadedAtFNVersion := 4300}
    # Enum used to describe why a playable stopped.
    playable_stop_reason<public> := enum<open>:
        # Stopped because Stop() was called.
        Explicit
        # Stopped when naturally finished.
        Finished

    @available {MinUploadedAtFNVersion := 4300}
    @experimental
    # This interface describes any abstract playable object in Verse that has Play/Pause/Resume/Stop semantics
    playable<native><public> := interface:
        # Begin updating from the starting state. Subsequent calls to Play() should restart.
        Play<public>():void

        # Pause updating. Calling Pause() when IsPaused = true should do nothing.
        Pause<public>():void

        # Resume updating. Calling Resume() when IsPaused = false should do nothing.
        Resume<public>():void

        # Pause, and reset to the initial state.
        # Should pass the `Explicit` reason to the `StopEvent`.
        # Should do nothing if `not IsPlaying`.
        Stop<public>():void

        # Indicates whether this playable is currently playing.
        var<protected> IsPlaying<public>:logic = external {}

        # Indicates whether this playable is currently paused.
        var<protected> IsPaused<public>:logic = external {}

        # Internal event used to signal when this playable has begun playing
        SignalablePlayEvent<final><protected>:event(tuple()) = external {}

        # Internal event used to signal when this playable has been paused
        SignalablePauseEvent<final><protected>:event(tuple()) = external {}

        # Internal event used to signal when this playable has been resumed
        SignalableResumeEvent<final><protected>:event(tuple()) = external {}

        # Internal event used to signal when this playable has been stopped
        SignalableStopEvent<final><protected>:event(playable_stop_reason) = external {}

        # Called after the playable transitions from `not IsPlaying` to `IsPlaying`.
        PlayEvent<final><public>:listenable(tuple()) = external {}

        # Called after the playable transitions from `not IsPaused` to `IsPaused`.
        PauseEvent<final><public>:listenable(tuple()) = external {}

        # Called after the playable transitions from `IsPaused` to `not IsPaused`.
        ResumeEvent<final><public>:listenable(tuple()) = external {}

        # Called when updating when the playable has finished or `Stop` has been called.
        # Supplies a reason for stopping, such as "finished" or "stopped explicitly".
        StopEvent<final><public>:listenable(playable_stop_reason) = external {}

    @available {MinUploadedAtFNVersion := 4300}
    # A listenable class that proxies to an inner implementation to prevent casting.
    proxy_listenable<native><public>(payload:type) := class<internal>(listenable(payload)):
        @available {MinUploadedAtFNVersion := 4210}
        (/Verse.org/Verse/proxy_listenable:)Verse_proxy_listenable_Variance_Inherited<private>():tuple(payload, payload, payload) = external {}

        (/Verse.org/Verse/proxy_listenable:)Verse_proxy_listenable_Variance<private>():tuple(payload, payload) = external {}

        # Subscribe to the underlying listenable with the specified callback.Identical in behavior to subscribing to the underlying listenable directly if it were accessible.
        Subscribe<override>(Callback:type {_(:payload):void})<transacts>:cancelable = external {}

        # Await the signal of the underlying listenable.Identical in behavior to awaiting the underlying listenable directly if it were accessible.
        Await<override>()<suspends>:payload = external {}

    @available {MinUploadedAtFNVersion := 4300}
    # Construct a new proxy listenable object by wrapping another listenable.
    MakeProxyListenable<native><public>(L:listenable(payload) where payload:type)<reads><converges>:proxy_listenable(payload)
    using {/Verse.org/Simulation}
    @available {MinUploadedAtFNVersion := 4300}
    @experimental
    timer<public> := class(clock, playable):
        @editable
        ReferenceClock<public>:clock

        @editable
        var PlayRate<public>:float = external {}

        @editable
        var StartSeconds<public>:float = external {}

        @editable
        var EndSeconds<public>:float = external {}

        SetSeconds<public>(NewSeconds:float):void = external {}

        GetSeconds<override><final>()<reads>:float = external {}

        Play<override>():void = external {}

        Pause<override>():void = external {}

        Resume<override>():void = external {}

        Stop<override>():void = external {}

    # Verse path: /Verse.org/Verse
    using {/Verse.org/Colors}
    # Writes `Message` to a dedicated `Print` log while displaying it in `Color` on the client screen for `Duration` seconds. By default, `Color` is `NamedColors.White` and `Duration` is `2.0` seconds.
    Print<native><public>(Message:string, ?Duration:float = external {}, ?Color:color = external {})<transacts>:void

    # Writes `Message` to a dedicated `Print` log while displaying it in `Color` on the client screen for `Duration` seconds. By default, `Color` is `NamedColors.White` and `Duration` is `2.0` seconds.
    Print<native><public>(Message:message, ?Duration:float = external {}, ?Color:color = external {})<transacts>:void

    # Writes `Message` to a dedicated `Print` log while displaying it in `Color` on the client screen for `Duration` seconds. By default, `Color` is `NamedColors.White` and `Duration` is `2.0` seconds.
    Print<public>(Message:diagnostic, ?Duration:float = external {}, ?Color:color = external {})<transacts>:void = external {}
    @available {MinUploadedAtFNVersion := 4100}
    # Implemented by classes to provide a method for modification evaluation.
    modifier<native><public>(t:type) := interface<computes>:
        (/Verse.org/Verse/modifier:)Verse_modifier_Variance<private>(:t):tuple(t) = external {}

        Evaluate<native_callable><public>(InValue:t)<reads>:t

    @available {MinUploadedAtFNVersion := 4100}
    # Modifier stacks provide an ordered application of modifiers.
    modifier_stack<native><public>(t:type) := class(modifier(t)):
        @available {MinUploadedAtFNVersion := 4210}
        (/Verse.org/Verse/modifier_stack:)Verse_modifier_stack_Variance_Inherited<private>(:t):tuple(t) = external {}

        (/Verse.org/Verse/modifier_stack:)Verse_modifier_stack_Variance<private>(:t, :t, :t, :t, :t):tuple(t, t, t, t, t) = external {}

        # Returns a t which is the input evaluated against each modifier in the stack, executed in stack order.
        Evaluate<override>(InValue:t)<reads>:t = external {}

        # Add a Modifier to the end of the stack, so it is evaluated after all existing modifiers.
        # Returns a cancelable which can be used to remove Modifier from the stack.
        AddModifier<public>(Modifier:modifier(t))<transacts>:cancelable = external {}

# Module import path: /Verse.org/Random
Random<public> := module:
    # Returns a uniformly distributed, cryptographically-secure random `float` between `Low` and `High`, inclusive. (`Low` and `High` can be out of order.)
    GetRandomFloat<native><public>(Low:float, High:float)<transacts>:float

    # Returns a uniformly distributed, cryptographically-secure random `int` between `Low` and `High`, inclusive. (`Low` and `High` can be out of order.)
    GetRandomInt<native><public>(Low:int, High:int)<transacts>:int

    # Makes an `array` with the same elements as `Input` shuffled in a random order.
    Shuffle<public>(Input:[]t where t:type)<transacts>:[]t = external {}

@available {MinUploadedAtFNVersion := 4200}
# Module import path: /Verse.org/Timeline
Timeline<public> := module:
    using {/Verse.org/Native}
    using {/Verse.org/Simulation}
    @available {MinUploadedAtFNVersion := 4200}
    # Abstract definition of any element that can be added to a timeline.See timeline_element_point and timeline_element_span.
    timeline_element<native><public> := class<abstract>(cancelable):
        @editable
        # Defines how this element's behavior should be ordered along with other elements on the same timeline.Element Begin/Update functions are sorted in ascending order using `Order`, while End functions are sorted in descending order.
        Order<native><public>:rational = external {}

    @available {MinUploadedAtFNVersion := 4200}
    # A timeline element that occupies a single point in time.Guaranteed to only update once when updated with continuous update ranges.
    timeline_element_point<native><public> := class<abstract>(timeline_element):
        @editable
        @editable {}
        # The time of this point. May be +/-Inf.NaN will never be updated or queried.
        var<private> Time<native><public>:float

        # Sets this point's time.
        SetTime<native><public>(NewTime:float)<transacts>:void

    @available {MinUploadedAtFNVersion := 4200}
    # A timeline element that spans a range of time.Begin/Update/End will be called in that order for each element. For any given update of its owning timeline, span events are called with the following semantics:    - End is called on any elements that have ended this update    - For each element existing at the current range, Begin is called (if necessary), then UpdateZero-duration spans will never have Begin/Update/End called on them.Therefore, spans are guaranteed to have at least one Update call in-between a Begin and End call
    timeline_element_span<native><public> := class<abstract>(timeline_element):
        @editable
        @editable {}
        # The time this span begins. Defaults to 0.0.Must be <> NaN and <= EndTime in order for it to be updated or queriedMay be +/- Inf
        var<private> BeginTime<native><public>:float = external {}

        @editable
        @editable {}
        # The time this span ends. Defaults to Inf.Must be <> NaN and >= BeginTime in order for it to be updated or queriedMay be +/- Inf.
        var<private> EndTime<native><public>:float = external {}

        # Called to modify the timeline's range by assigning its begin and end times.
        SetRange<native><public>(NewBeginTime:float, NewEndTime:float)<transacts>:void

# Verse path: /Verse.org
# Module import path: /Verse.org/Colors
Colors<public> := module:
    using {/Verse.org/Native}
    using {/Verse.org/Simulation}
    @import_as("/*.FVColor")
    # Represents colors as RGB triples in the ACES 2065-1 color space.
    # Component values are linear (i.e. `*gamma* = 1.0`).
    color<native><public> := struct<concrete><computes><persistable><uht_comparable>:
        @editable
        # Red component of this `color`.
        R<native><public>:float = external {}

        @editable
        # Green component of this `color`.
        G<native><public>:float = external {}

        @editable
        # Blue component of this `color`.
        B<native><public>:float = external {}

    # Makes an ACES 2065-1 `color` from the component-wise sum of `c0` and `c1`.
    (/Verse.org/Colors:)operator'+'<native><public>(c0:color, c1:color)<converges>:color

    # Makes an ACES 2065-1 `color` from the component-wise difference of `c0` and `c1`.
    (/Verse.org/Colors:)operator'-'<native><public>(c0:color, c1:color)<converges>:color

    # Makes an ACES 2065-1 `color` from the component-wise product of `c0` and `c1`.
    (/Verse.org/Colors:)operator'*'<native><public>(c0:color, c1:color)<converges>:color

    # Makes an ACES 2065-1 `color` from each component of `c` scaled by `factor`.
    (/Verse.org/Colors:)operator'*'<native><public>(c:color, factor:float)<converges>:color

    # Makes an ACES 2065-1 `color` from each component of `c` scaled by `factor`.
    (/Verse.org/Colors:)operator'*'<native><public>(c:color, factor:int)<converges>:color

    # Makes an ACES 2065-1 `color` from each component of `c` scaled by `factor`.
    (/Verse.org/Colors:)operator'*'<native><public>(factor:float, c:color)<converges>:color

    # Makes an ACES 2065-1 `color` from each component of `c` scaled by `factor`.
    (/Verse.org/Colors:)operator'*'<native><public>(factor:int, c:color)<converges>:color

    # Makes an ACES 2065-1 `color` from each component of `c` divided by `factor`.
    (/Verse.org/Colors:)operator'/'<native><public>(c:color, factor:float)<decides><converges>:color

    # Makes an ACES 2065-1 `color` from each component of `c` divided by `factor`.
    (/Verse.org/Colors:)operator'/'<native><public>(c:color, factor:int)<decides><converges>:color

    # Makes an ACES 2065-1 `color` from sRGB components `Red`, `Green`, and `Blue`.
    # Normal sRGB component values are between `0.0` and `1.0`, but this can handle larger values.
    MakeColorFromSRGB<native><public>((local:)Red:float, (local:)Green:float, (local:)Blue:float)<converges>:color

    # Makes an sRGB `tuple` by converting `InColor` from an ACES 2065-1 `color` to sRGB.
    MakeSRGBFromColor<native><public>(InColor:color)<converges>:tuple(float, float, float)

    # Makes an ACES 2065-1 `color` from the integer sRGB components `Red`, `Green`, and `Blue`.
    # Valid sRGB component values are between '0' and '255', inclusive.
    MakeColorFromSRGBValues<native><public>((local:)Red:int, (local:)Green:int, (local:)Blue:int)<converges>:color

    # Makes an ACES 2065-1 `color` from a CSS-style sRGB `hexString`. Supported formats are:
    #  * RGB
    #  * RRGGBB
    #  * RRGGBBAA
    #  * #RGB
    #  * #RRGGBB
    #  * #RRGGBBAA
    # An invalid hex string will return `Black`.
    MakeColorFromHex<native><public>(hexString:string)<converges>:color

    # Makes an ACES 2065-1 `color` from `Hue`, `Saturation`, and `Value` components.
    # Components use the HSV color model in the sRGB color space. Expected ranges:
    #  * `0.0 <= Hue <= 360.0`
    #  * `0.0 <= Saturation <= 1.0`
    #  * `0.0 <= Value <= 1.0`
    # Values out of expected ranges will undergo range reduction and conversion.
    MakeColorFromHSV<native><public>(Hue:float, Saturation:float, Value:float)<converges>:color

    # Makes an HSV `tuple` by converting `InColor` from an ACES 2065-1 `color` to sRGB and applying the HSV color model.
    MakeHSVFromColor<native><public>(InColor:color):tuple(float, float, float)

    # Makes an ACES 2065-1 `color` from the chromaticity of a blackbody radiator at `Temperature` Kelvin.
    # `Temperature` is clamped such that `0 <= Temperature`.
    MakeColorFromTemperature<native><public>(Temperature:float)<converges>:color

    # Module import path: /Verse.org/Colors/NamedColors
    # Color presets from CSS Color Module 3 Extended color keywords.
    NamedColors<public> := module:
        AliceBlue<public>:color = external {}

        AntiqueWhite<public>:color = external {}

        Aqua<public>:color = external {}

        Aquamarine<public>:color = external {}

        Azure<public>:color = external {}

        Beige<public>:color = external {}

        Bisque<public>:color = external {}

        Black<public>:color = external {}

        BlanchedAlmond<public>:color = external {}

        Blue<public>:color = external {}

        BlueViolet<public>:color = external {}

        Brown<public>:color = external {}

        Burlywood<public>:color = external {}

        CadetBlue<public>:color = external {}

        Chartreuse<public>:color = external {}

        Chocolate<public>:color = external {}

        Coral<public>:color = external {}

        CornflowerBlue<public>:color = external {}

        Cornsilk<public>:color = external {}

        Crimson<public>:color = external {}

        Cyan<public>:color = external {}

        DarkBlue<public>:color = external {}

        DarkCyan<public>:color = external {}

        DarkGoldenrod<public>:color = external {}

        DarkGray<public>:color = external {}

        DarkGreen<public>:color = external {}

        DarkGrey<public>:color = external {}

        DarkKhaki<public>:color = external {}

        DarkMagenta<public>:color = external {}

        DarkOliveGreen<public>:color = external {}

        DarkOrange<public>:color = external {}

        DarkOrchid<public>:color = external {}

        DarkRed<public>:color = external {}

        DarkSalmon<public>:color = external {}

        DarkSeaGreen<public>:color = external {}

        DarkSlateBlue<public>:color = external {}

        DarkSlateGray<public>:color = external {}

        DarkSlateGrey<public>:color = external {}

        DarkTurquoise<public>:color = external {}

        DarkViolet<public>:color = external {}

        DeepPink<public>:color = external {}

        DeepSkyBlue<public>:color = external {}

        DimGray<public>:color = external {}

        DimGrey<public>:color = external {}

        DodgerBlue<public>:color = external {}

        Firebrick<public>:color = external {}

        FloralWhite<public>:color = external {}

        ForestGreen<public>:color = external {}

        Fuchsia<public>:color = external {}

        Gainsboro<public>:color = external {}

        GhostWhite<public>:color = external {}

        Gold<public>:color = external {}

        Goldenrod<public>:color = external {}

        Gray<public>:color = external {}

        Green<public>:color = external {}

        GreenYellow<public>:color = external {}

        Grey<public>:color = external {}

        Honeydew<public>:color = external {}

        Hotpink<public>:color = external {}

        IndianRed<public>:color = external {}

        Indigo<public>:color = external {}

        Ivory<public>:color = external {}

        Khaki<public>:color = external {}

        Lavender<public>:color = external {}

        LavenderBlush<public>:color = external {}

        LawnGreen<public>:color = external {}

        LemonChiffon<public>:color = external {}

        LightBlue<public>:color = external {}

        LightCoral<public>:color = external {}

        LightCyan<public>:color = external {}

        LightGoldenrodYellow<public>:color = external {}

        LightGray<public>:color = external {}

        LightGreen<public>:color = external {}

        LightGrey<public>:color = external {}

        LightPink<public>:color = external {}

        LightSalmon<public>:color = external {}

        LightSeaGreen<public>:color = external {}

        LightSkyBlue<public>:color = external {}

        LightSlateGray<public>:color = external {}

        LightSlateGrey<public>:color = external {}

        LightSteelBlue<public>:color = external {}

        LightYellow<public>:color = external {}

        Lime<public>:color = external {}

        LimeGreen<public>:color = external {}

        Linen<public>:color = external {}

        Magenta<public>:color = external {}

        Maroon<public>:color = external {}

        MediumAquamarine<public>:color = external {}

        MediumBlue<public>:color = external {}

        MediumOrchid<public>:color = external {}

        MediumPurple<public>:color = external {}

        MediumSeaGreen<public>:color = external {}

        MediumSlateBlue<public>:color = external {}

        MediumSpringGreen<public>:color = external {}

        MediumTurquoise<public>:color = external {}

        MediumVioletRed<public>:color = external {}

        MidnightBlue<public>:color = external {}

        MintCream<public>:color = external {}

        MistyRose<public>:color = external {}

        Moccasin<public>:color = external {}

        NavajoWhite<public>:color = external {}

        Navy<public>:color = external {}

        OldLace<public>:color = external {}

        Olive<public>:color = external {}

        OliveDrab<public>:color = external {}

        Orange<public>:color = external {}

        OrangeRed<public>:color = external {}

        Orchid<public>:color = external {}

        PaleGoldenrod<public>:color = external {}

        PaleGreen<public>:color = external {}

        PaleTurquoise<public>:color = external {}

        PaleVioletred<public>:color = external {}

        PapayaWhip<public>:color = external {}

        PeachPuff<public>:color = external {}

        Peru<public>:color = external {}

        Pink<public>:color = external {}

        Plum<public>:color = external {}

        PowderBlue<public>:color = external {}

        Purple<public>:color = external {}

        Red<public>:color = external {}

        RosyBrown<public>:color = external {}

        RoyalBlue<public>:color = external {}

        SaddleBrown<public>:color = external {}

        Salmon<public>:color = external {}

        SandyBrown<public>:color = external {}

        SeaGreen<public>:color = external {}

        SeaShell<public>:color = external {}

        Sienna<public>:color = external {}

        Silver<public>:color = external {}

        SkyBlue<public>:color = external {}

        SlateBlue<public>:color = external {}

        SlateGray<public>:color = external {}

        SlateGrey<public>:color = external {}

        Snow<public>:color = external {}

        SpringGreen<public>:color = external {}

        SteelBlue<public>:color = external {}

        (/Verse.org/Colors/NamedColors:)Tan<public>:color = external {}

        Teal<public>:color = external {}

        Thistle<public>:color = external {}

        Tomato<public>:color = external {}

        Turquoise<public>:color = external {}

        Violet<public>:color = external {}

        Wheat<public>:color = external {}

        White<public>:color = external {}

        WhiteSmoke<public>:color = external {}

        Yellow<public>:color = external {}

        YellowGreen<public>:color = external {}

    @available {MinUploadedAtFNVersion := 3800}
    @import_as("/*.FVColorAlpha")
    # Represents colors as RGB triples in the ACES 2065-1 color space with an additional alpha channel A.
    # This reasons about the `Color` and alpha (`A`) as separate concepts instead of as a single concept.
    # All values are stored strictly as unopinionated floats but, when interpreted as a color with alpha,
    # ranges for `A` are `0.0` (transparent) to `1.0` (opaque). Color values are not premultiplied.
    # Component values are linear (i.e. `*gamma* = 1.0`).
    color_alpha<native><public> := struct<concrete><computes><persistable><uht_comparable>:
        @editable
        # `Color` component of this `color_alpha`.
        Color<native><public>:color = external {}

        @editable
        # Alpha component of this `color_alpha`.
        A<native><public>:float = external {}

    @available {MinUploadedAtFNVersion := 3800}
    # Makes a new `color_alpha` from individual `R`, `G`, `B`, `A` component values.
    MakeColorAlpha<public>(R:float, G:float, B:float, ?A:float = external {})<computes>:color_alpha = external {}

    @available {MinUploadedAtFNVersion := 3800}
    # Blend colors `CA1` and `CA2` with `CA1` over `CA2` using two non-premultiplied `color_alpha` values.
    # Alpha components are clamped between `0.0` and `1.0`. Fails if the value of both clamped Alpha components are `0.0`.
    Over<public>(CA1:color_alpha, CA2:color_alpha)<decides><reads>:color_alpha = external {}

# Verse path: /Verse.org
# Module import path: /Verse.org/SpatialMath
SpatialMath<public> := module:
    using {/Verse.org/Simulation}
    using {/Verse.org/Native}
    @import_as("/*.FVRotation")
    # An abstract representation of an orientation change in 3d-space.
    rotation<native><public> := struct<concrete><uht_comparable>:

    @available {MinUploadedAtFNVersion := 3600}
    @vm_no_effect_token
    # Makes a `rotation` from `Axis` and `Angle` in radians using a right-handed sign convention (e.g. a positive rotation around Up takes Forward to Left).
    MakeRotationRadians<native><public>(Axis:vector3, Angle:float)<reads><converges>:rotation

    @available {MinUploadedAtFNVersion := 3600}
    # Degrees version of `MakeRotationRadians`
    MakeRotationDegrees<public>(Axis:vector3, Angle:float)<reads>:rotation = external {}

    @available {MinUploadedAtFNVersion := 3600}
    # Makes a `rotation` by applying a pre-rotation of `YawAngle` followed by `PitchAngle` and then `RollAngle`, in that order:
    #  * *yaw* is right-handed rotation about the Down axis,
    #  * *pitch* is right-handed rotation about the Right axis,
    #  * *roll* is right-handed rotation about the Forward axis.
    MakeRotationFromYawPitchRollRadians<public>(YawAngle:float, PitchAngle:float, RollAngle:float)<reads>:rotation = external {}

    @vm_no_effect_token
    # Degrees version of `MakeRotationFromYawPitchRollRadians`
    MakeRotationFromYawPitchRollDegrees<native><public>(YawAngle:float, PitchAngle:float, RollAngle:float)<reads><converges>:rotation

    @available {MinUploadedAtFNVersion := 3600}
    @vm_no_effect_token
    # Makes a `rotation` by applying a post-rotation of `LeftAxisAngle` followed by `UpAxisAngle` and then `ForwardAxisAngle `in that order. Right-handed convention (e.g. a positive rotation around Up takes +Forward to Left).
    MakeRotationFromEulerRadians<native><public>(LeftAxisAngle:float, UpAxisAngle:float, ForwardAxisAngle:float)<reads><converges>:rotation

    @available {MinUploadedAtFNVersion := 3600}
    # Degrees version of `MakeRotationFromEulerRadians`
    MakeRotationFromEulerDegrees<public>(LeftAxisAngle:float, UpAxisAngle:float, ForwardAxisAngle:float)<reads>:rotation = external {}

    # Makes the identity `rotation`.
    IdentityRotation<native><public>()<converges>:rotation

    @vm_no_effect_token
    # Returns the distance between `Rotation1` and `Rotation2`. The result will be between:
    #  * `0.0`, representing equivalent rotations and
    #  * `1.0` representing rotations which are 180 degrees apart (i.e., the shortest rotation between them is 180 degrees around some axis).
    Distance<native><public>(Rotation1:rotation, Rotation2:rotation)<reads><converges>:float

    @available {MinUploadedAtFNVersion := 3600}
    @vm_no_effect_token
    # Returns the smallest angular distance between `Rotation1` and `Rotation2` in radians.
    AngularDistanceRadians<native><public>(Rotation1:rotation, Rotation2:rotation)<reads><converges>:float

    @available {MinUploadedAtFNVersion := 3600}
    # Degrees version of `AngularDistanceRadians`.
    AngularDistanceDegrees<public>(Rotation1:rotation, Rotation2:rotation)<reads>:float = external {}

    @available {MinUploadedAtFNVersion := 3600}
    @vm_no_effect_token
    # Apply a `PreRotation` to `PostRotation` as `v * PreRotation * PostRotation`.
    (/Verse.org/SpatialMath:)operator'*'<native><public>(PreRotation:rotation, PostRotation:rotation)<reads><converges>:rotation

    @available {MinUploadedAtFNVersion := 3600}
    # Makes a `tuple(float, float, float)` with three elements:
    #  * *yaw* of `rotation` in radians
    #  * *pitch* of `rotation` in radians
    #  * *roll* of `rotation` in radians
    # using the conventions of `MakeRotationFromYawPitchRollRadians`.
    (Rotation:rotation).GetYawPitchRollRadians<public>()<reads>:tuple(float, float, float) = external {}

    @available {MinUploadedAtFNVersion := 3600}
    @vm_no_effect_token
    # Degrees version of `GetYawPitchRollRadians`.
    (Rotation:rotation).GetYawPitchRollDegrees<native><public>()<reads><converges>:tuple(float, float, float)

    @available {MinUploadedAtFNVersion := 3600}
    @vm_no_effect_token
    # Makes a `tuple(float, float, float)` with three elements:
    #  * *left axis* `rotation` in radians
    #  * *up axis* of `rotation` in radians
    #  * *forward axis* of `rotation` in radians
    # using the conventions of `MakeRotationEulerRadians`.
    (Rotation:rotation).GetEulerRadians<native><public>()<reads><converges>:tuple(float, float, float)

    @available {MinUploadedAtFNVersion := 3600}
    # Degrees version of `GetEulerRadians`.
    (Rotation:rotation).GetEulerDegrees<public>()<reads>:tuple(float, float, float) = external {}

    @vm_no_effect_token
    # Makes a `vector3` from the axis of `rotation` for an right-handed angle.
    # If `rotation` is nearly identity, this will return the +Forward axis. See also `GetAngleRadians`.
    (Rotation:rotation).GetAxis<native><public>()<reads><converges>:vector3

    @available {MinUploadedAtFNVersion := 3600}
    @vm_no_effect_token
    # Returns the radians of right-handed `rotation` around the axis of `rotation`. See also `GetAxis`.
    (Rotation:rotation).GetAngleRadians<native><public>()<reads><converges>:float

    @available {MinUploadedAtFNVersion := 3600}
    # Degrees version of GetAngleRadians
    (Rotation:rotation).GetAngleDegrees<public>()<reads>:float = external {}

    @vm_no_effect_token
    # Makes the smallest angular `rotation` from `InitialVector` to `FinalVector` two vectors of arbitrary length such that:
    # `InitialVector * MakeShortestRotationBetween(InitialVector, FinalVector) = FinalVector` and
    # `MakeShortestRotationBetween(InitialVector, FinalVector)?.GetAngleRadians()` is as small as possible.
    MakeShortestRotationBetween<native><public>(InitialVector:vector3, FinalVector:vector3)<reads><converges>:rotation

    @vm_no_effect_token
    # Used to perform spherical linear interpolation between `From` (when `Ratio = 0.0`) and `To` (when `Ratio = 1.0`). Expects `0.0 <= Ratio <= 1.0`.
    Slerp<native><public>(InitialRotation:rotation, FinalRotation:rotation, Ratio:float)<reads><converges>:rotation

    @vm_no_effect_token
    # Makes a `vector3` by applying `Rotation` to `Vector`.
    (/Verse.org/SpatialMath:)operator'*'<native><public>(Vector:vector3, Rotation:rotation)<reads><converges>:vector3

    @vm_no_effect_token
    # Makes a `rotation` by inverting `Rotation` such that `ApplyRotation(Rotation, Rotation.Invert())) = IdentityRotation`.
    (Rotation:rotation).Invert<native><public>()<reads><converges>:rotation

    # Returns `Rotation` if it does not contain `NaN`, `Inf` or `-Inf`.
    (Rotation:rotation).(/Verse.org/SpatialMath:)IsFinite<native><public>()<decides><converges>:rotation

    # Makes a unit `vector3` pointing in the *forward* rotated direction.
    # This is equivalent to: `vector3{Forward:=1.0, Left:=0.0, Up:=0.0} * Rotation`.
    (Rotation:rotation).GetForwardAxis<public>()<reads>:vector3 = external {}

    # Makes a unit `vector3` pointing in the *left* rotated direction.
    # This is equivalent to: `vector3{Forward:=0.0, Left:=1.0, Up:=0.0} * Rotation`.
    (Rotation:rotation).GetLeftAxis<public>()<reads>:vector3 = external {}

    # Makes a unit `vector3` pointing in the *up* rotated direction.
    # This is equivalent to: `vector3{Forward:=0.0, Left:=0.0, Up:=1.0} * Rotation`.
    (Rotation:rotation).GetUpAxis<public>()<reads>:vector3 = external {}

    # Makes a `string` representation of `rotation` in axis/degrees format with a right-handed sign convention.
    # `ToString(MakeRotationRadians(vector3{Left:=0.0, Up:=0.0, Forward:=1.0}, PiFloat/2.0))` produces the string: `"{Axis = {Left=0.000000, Up=0.000000, Forward=1.000000}, Angle = 90.000000}"`.
    (/Verse.org/SpatialMath:)ToString<public>(Rotation:rotation)<reads>:string = external {}

    # Returns radians from `Degrees`.
    DegreesToRadians<public>(Degrees:float)<reads>:float = external {}

    # Returns degrees from `Radians`.
    RadiansToDegrees<public>(Radians:float)<reads>:float = external {}

    @import_as("/*.FVTransform")
    # A combination of scale, rotation, and translation, applied in that order.
    transform<native><public> := struct<concrete><computes><uht_comparable>:
        @editable
        # The location of this `transform`.
        Translation<native><public>:vector3 = external {}

        @editable
        # The rotation of this `transform`.
        Rotation<native><public>:rotation = external {}

        @editable
        # The scale of this `transform`.
        Scale<native><public>:vector3 = external {}

    # Makes a `vector3` by applying `InTransform` to `InVector`.
    (/Verse.org/SpatialMath:)operator'*'<public>(InVector:vector3, InTransform:transform)<reads>:vector3 = external {}

    # Makes a `string` representation of `InTransform` where the result is on the form.
    # `"{Translation = {ToString(`InTransform.Translation`)}, Rotation = {ToString(`InTransform.Rotation`)}, Scale = {ToString(`InTransform.Scale`)}}".
    (/Verse.org/SpatialMath:)ToString<public>(InTransform:transform)<reads>:string = external {}

    @import_as("/*.FVVector3")
    # 3-dimensional vector with `float` components.
    vector3<native><public> := struct<concrete><computes><persistable><uht_comparable>:
        @editable
        # The Left (was -Y) component of this vector.
        Left<native><public>:float = external {}

        @editable
        # The Up (was Z) component of this vector.
        Up<native><public>:float = external {}

        @editable
        # The Forward (was X) component of this vector.
        Forward<native><public>:float = external {}

    # Makes a `vector3` by inverting the `SurfaceNormal` component of `Direction`.
    ReflectVector<public>(Direction:vector3, SurfaceNormal:vector3)<reads>:vector3 = external {}

    # Returns the dot product of `V1` and `V2`.
    DotProduct<public>(V1:vector3, V2:vector3)<reads>:float = external {}

    # Returns the left-handed cross product of `V1` and `V2`.
    CrossProductLeftHanded<public>(V1:vector3, V2:vector3)<reads>:vector3 = external {}

    @available {MinUploadedAtFNVersion := 3600}
    # Returns the right-handed cross product of `V1` and `V2`.
    CrossProduct<public>(V1:vector3, V2:vector3)<reads>:vector3 = external {}

    # Returns the Euclidean distance between `V1` and `V2`.
    Distance<public>(V1:vector3, V2:vector3)<reads>:float = external {}

    # Returns the squared Euclidean distance between `V1` and `V2`.
    DistanceSquared<public>(V1:vector3, V2:vector3)<reads>:float = external {}

    # Returns the 2-D Euclidean distance between `V1` and `V2` by ignoring the difference in `Up`.
    DistanceForwardLeft<public>(V1:vector3, V2:vector3)<reads>:float = external {}

    # Returns the squared 2-D Euclidean distance between `V1` and `V2` by ignoring their difference in `Up`.
    DistanceSquaredForwardLeft<public>(V1:vector3, V2:vector3)<reads>:float = external {}

    # Makes a unit length `vector3` pointing in the same direction of `V`.
    (V:vector3).MakeUnitVector<public>()<reads>:vector3 = external {}

    # Makes a `string` representation of `V`.
    (/Verse.org/SpatialMath:)ToString<public>(V:vector3)<reads>:string = external {}

    # Returns the length of `V`.
    (V:vector3).Length<public>()<reads>:float = external {}

    # Returns the squared length of `V`.
    (V:vector3).LengthSquared<public>()<computes>:float = external {}

    # Returns the length of `V` as if `V.Up = 0.0`.
    (V:vector3).LengthForwardLeft<public>()<reads>:float = external {}

    # Returns the squared length of `V` as if `V.Up = 0.0`.
    (V:vector3).LengthSquaredForwardLeft<public>()<reads>:float = external {}

    # Used to linearly interpolate/extrapolate between `From` (when `Parameter = 0.0`) and `To` (when `Parameter = 1.0`). Expects that all arguments are finite.
    # Returns `From*(1 - Parameter) + To*Parameter`.
    (/Verse.org/SpatialMath:)Lerp<public>(From:vector3, To:vector3, Parameter:float)<reads>:vector3 = external {}

    # Makes a `vector3` by inverting the signs of `Operand`.
    (/Verse.org/SpatialMath:)prefix'-'<public>(Operand:vector3)<computes>:vector3 = external {}

    # Makes a `vector3` by component-wise addition of `Left` and `Right`.
    (/Verse.org/SpatialMath:)operator'+'<public>(Left:vector3, Right:vector3)<computes>:vector3 = external {}

    # Makes a `vector3` by component-wise subtraction of `Right` from `Left`.
    (/Verse.org/SpatialMath:)operator'-'<public>(Left:vector3, Right:vector3)<computes>:vector3 = external {}

    # Makes a `vector3` by component-wise multiplication of `Left` and `Right`.
    (/Verse.org/SpatialMath:)operator'*'<public>(Left:vector3, Right:vector3)<computes>:vector3 = external {}

    # Makes a `vector3` by multiplying the components of `Left` by `Right`.
    (/Verse.org/SpatialMath:)operator'*'<public>(Left:vector3, Right:float)<computes>:vector3 = external {}

    # Makes a `vector3` by multiplying the components of `Right` by `Left`.
    (/Verse.org/SpatialMath:)operator'*'<public>(Left:float, Right:vector3)<computes>:vector3 = external {}

    # Makes a `vector3` by dividing the components of `Left` by `Right`.
    (/Verse.org/SpatialMath:)operator'/'<public>(Left:vector3, Right:float)<computes>:vector3 = external {}

    # Makes a `vector3` by component-wise division of `Left` by `Right`.
    (/Verse.org/SpatialMath:)operator'/'<public>(Left:vector3, Right:vector3)<computes>:vector3 = external {}

    # Returns `V` if all components are finite.
    # Fails if any of the components are not finite.
    (V:vector3).(/Verse.org/SpatialMath:)IsFinite<public>()<computes><decides>:vector3 = external {}

    # Succeeds when each component of `V` is within `AbsoluteTolerance` of `0.0`.
    (V:vector3).(/Verse.org/SpatialMath:)IsAlmostZero<public>(AbsoluteTolerance:float)<computes><decides>:void = external {}

    # Succeeds when each component of `V1` and `V2` are within `AbsoluteTolerance` of each other.
    (/Verse.org/SpatialMath:)IsAlmostEqual<public>(V1:vector3, V2:vector3, AbsoluteTolerance:float)<computes><decides>:void = external {}
Presentation<public> := module:
    # Verse path: /Verse.org/Presentation
    using {/Verse.org/Simulation}
    using {/Verse.org/SceneGraph}
    # Component that holds the details for an entity, such as name and description.
    description_component<native><public> := class<final_super>(component, has_description):
        var Name<override>:message = external {}

        var Description<override>:message = external {}

        var ShortDescription<override>:message = external {}

        OnBeginSimulation<override>():void = external {}

        OnEndSimulation<override>():void = external {}

    # Interface that provides descriptive names or text.
    has_description<native><public> := interface:
        @editable
        # The display name of this entity.
        var Name<public>:message

        @editable
        # The full description of this entity.
        var Description<public>:message

        @editable
        # A shortened description of this entity.
        var ShortDescription<public>:message

@available {MinUploadedAtFNVersion := 4400}
@experimental
# Module import path: /Verse.org/Navigation
# A set of navigation tools for moving through the world.
Navigation<public> := module:
    using {/Verse.org/Diagnostics}
    using {/Verse.org/Native}
    using {/Verse.org/SpatialMath}
    using {/Verse.org/SceneGraph}
    @available {MinUploadedAtFNVersion := 4400}
    @experimental
    @export_metadata {Category := "NavigationRequirements"; Key := "Default"; Value := ""}
    # Finds a path for `Instigator` from `StartPosition` to `DestinationPosition`, both world positions in centimeters. Returns the path, or why no path was found.
    (Instigator:entity).FindPath<public>(StartPosition:(/Verse.org/SpatialMath:)vector3, DestinationPosition:(/Verse.org/SpatialMath:)vector3)<transacts>:result(navigation_path, navigation_path_error) = external {}

    @available {MinUploadedAtFNVersion := 4400}
    @experimental
    # The path one `FindPath` call found. Its segments never change; each call returns a new instance.
    navigation_path<public> := class<epic_internal>:
        @experimental
        @available {MinUploadedAtFNVersion := 4400}
        # `true` when the path ends at `DestinationPosition`; `false` when it ends at the reachable point closest to it.
        CanReachDestination<public>:logic

        @experimental
        @available {MinUploadedAtFNVersion := 4400}
        # The path's segments, from `StartPosition` to `DestinationPosition`, or to the closest reachable point when the path is partial; each starts where the previous one ends. One segment when both are the same point.
        Segments<public>:[]navigation_path_segment

        @experimental
        @available {MinUploadedAtFNVersion := 4400}
        # Fires once, with no value, when the world along this path changes, for example when a wall is built across it. An `Await` or `Subscribe` that starts after it fired receives nothing; use `IsStale`.
        StaleEvent<public>:listenable(tuple()) = external {}

        @available {MinUploadedAtFNVersion := 4400}
        @experimental
        # Succeeds if the world along this path changed after the path was found, so the path may be out of date and a new `FindPath` call may return a different one. This is when `StaleEvent` fires. Fails if nothing along the path has changed yet.
        IsStale<public>()<transacts><decides>:void = external {}

    @available {MinUploadedAtFNVersion := 4400}
    @experimental
    # Why `FindPath` returned no path. Each subclass is one reason.
    navigation_path_error<public> := class<abstract><computes><castable><epic_internal>:

    @available {MinUploadedAtFNVersion := 4400}
    @experimental
    # `Instigator` is gone or not in the scene.
    navigation_path_invalid_instigator_error<public> := class<computes><epic_internal>(navigation_path_error):

    @available {MinUploadedAtFNVersion := 4400}
    @experimental
    # There is currently no navigable point at the start.
    navigation_path_start_non_navigable_error<public> := class<computes><epic_internal>(navigation_path_error):

    @available {MinUploadedAtFNVersion := 4400}
    @experimental
    # There is currently no navigable point at the destination.
    navigation_path_destination_non_navigable_error<public> := class<computes><epic_internal>(navigation_path_error):

    @available {MinUploadedAtFNVersion := 4400}
    @experimental
    # A place where a path segment starts or ends.
    navigation_point<public> := class<unique><castable><epic_internal>:
        @experimental
        @available {MinUploadedAtFNVersion := 4400}
        # The point's world position, in centimeters.
        Position<public>:(/Verse.org/SpatialMath:)vector3

    @available {MinUploadedAtFNVersion := 4400}
    @experimental
    # One segment of a path, from `Start` to `End`.
    navigation_path_segment<public> := class<unique><castable><epic_internal>:
        @experimental
        @available {MinUploadedAtFNVersion := 4400}
        # Where this segment starts.
        Start<public>:navigation_point

        @experimental
        @available {MinUploadedAtFNVersion := 4400}
        # Where this segment ends.
        End<public>:navigation_point

AgentGroup<public> := module:
    # Verse path: /Verse.org/AgentGroup
    using {/Verse.org/Simulation}
    using {/Verse.org/Native}
    @available {MinUploadedAtFNVersion := 4000}
    # Interface that defines a class as being usable as member info in an agent group
    member_info_interface<native><public> := interface:

    @available {MinUploadedAtFNVersion := 4000}
    # Interface that defines a class as providing an agent group.
    agent_group_interface<native><public>(member_info:subtype(member_info_interface)) := interface<unique>:
        (/Verse.org/AgentGroup/agent_group_interface:)AgentGroup_agent_group_interface_Variance<private>():tuple(member_info, member_info, member_info, member_info) = external {}

        # Get the members of this agent group with their member info
        GetMemberMap<native_callable><public>()<reads>:[agent]member_info

        # Signalled whenever an agent successfully joins this agent group. Passes in the agent that joined along with their member_info.
        AddMemberEvent<public>:listenable(tuple(agent, member_info))

        # Signalled whenever an agent successfully leaves this agent group. Passes in the agent that left along with their member_info.
        RemoveMemberEvent<public>:listenable(tuple(agent, member_info))

        # Signalled whenever the MemberInfo class is re-instantiated for a given agent. Passes in the agent that was updated along with their new member_info.
        MemberInfoChangeEvent<public>:listenable(tuple(agent, member_info))

    @available {MinUploadedAtFNVersion := 4000}
    # An agent group is defined as a set of agents that share a common ownership. This class stores agents and specific information about each member via the member_info type provided.
    agent_group<native><public>(member_info:subtype(member_info_interface)) := class<unique>(agent_group_interface(member_info)):
        @available {MinUploadedAtFNVersion := 4210}
        (/Verse.org/AgentGroup/agent_group:)AgentGroup_agent_group_Variance_Inherited<private>():tuple(member_info, member_info, member_info, member_info) = external {}

        (/Verse.org/AgentGroup/agent_group:)AgentGroup_agent_group_Variance<private>(:member_info, :member_info, :member_info, :member_info, :member_info):tuple(member_info, member_info, member_info, member_info) = external {}

        var (/Verse.org/AgentGroup/agent_group:)AgentGroup_agent_group_VarVariance<private>:?tuple(member_info) = external {}

        # Get the members of this agent group with their member info
        GetMemberMap<override><native_callable>()<reads>:[agent]member_info = external {}

        # Adds `Agent` to this agent group with `MemberInfo`, and signals `AddMemberEvent`. If `Agent` is already a member, replaces its member info with `MemberInfo` and signals `MemberInfoChangeEvent`. Returns `void` if the add or replacement is successful, or an error if it fails.
        AddMember<public>(Agent:agent, MemberInfo:member_info)<transacts>:result(void, add_member_error) = external {}

        # Attempt to remove the given agent from this agent group. This function returns a result that will either succeed or return an error.
        RemoveMember<public>(Agent:agent)<transacts>:result(void, remove_member_error) = external {}

        # Signalled whenever an agent successfully joins this agent group. Passes in the agent that joined along with their member_info.
        AddMemberEvent<override><native><final>:listenable(tuple(agent, member_info)) = external {}

        # Signalled whenever an agent successfully leaves this agent group. Passes in the agent that left along with their member_info.
        RemoveMemberEvent<override><native><final>:listenable(tuple(agent, member_info)) = external {}

        # Signalled whenever the MemberInfo class is re-instantiated for a given agent. Passes in the agent that was updated along with their new member_info.
        MemberInfoChangeEvent<override><native><final>:listenable(tuple(agent, member_info)) = external {}

    @available {MinUploadedAtFNVersion := 4000}
    # Base class for all errors returned from agent_group.AddMember.
    add_member_error<native><public> := class<computes>:

    @available {MinUploadedAtFNVersion := 4000}
    # Base class for all errors returned from agent_group.RemoveMember.
    remove_member_error<native><public> := class<computes>:

@available {MinUploadedAtFNVersion := 4000}
# Module import path: /Verse.org/Input
Input<public> := module:
    using {/Verse.org/SpatialMath}
    using {/Verse.org/Assets}
    using {/Verse.org/SceneGraph}
    using {/Verse.org/Simulation}
    using {/Verse.org/Native}
    @available {MinUploadedAtFNVersion := 4110}
    # Module import path: /Verse.org/Input/Gameplay
    # The module contains input mappings that are available during gameplay.
    Gameplay<public> := module:
        using {/Verse.org/Native}
        using {/Verse.org/Assets}
        @available {MinUploadedAtFNVersion := 4110}
        HotbarMapping<public>:input_mapping = external {}

    # Represents the player's current preferred input method.
    input_method<native><public> := enum<open>:
        KeyboardAndMouse
        Gamepad
        Touch

    # Flags for input devices currently available to the player. Updates at runtime as devices connect or disconnect. `Touch` is a platform capability and does not change during a session. On desktop, `Keyboard` and `Mouse` report the platform's capability and are always true.
    available_input_devices<native><public> := struct:
        Gamepad<native><public>:logic = external {}

        Keyboard<native><public>:logic = external {}

        Mouse<native><public>:logic = external {}

        Touch<native><public>:logic = external {}

    @available {MinUploadedAtFNVersion := 4000}
    # Access input-related data and settings for a player.
    GetPlayerInput<native><public>(Player:player)<transacts><decides>:player_input

    @available {MinUploadedAtFNVersion := 4000}
    # Input_events is a container for user input events which can be subscribed to.
    #   * Use the 'GetPlayerInput' and 'GetInputEvents' functions to retrieve an input_events object for a given player.
    #   * Low-level notifications of current user input: BeginDetectEvent, DetectionOngoingEvent, and EndDetectEvent.
    #   * High-level notifications of triggered events: TriggerActivationEvent and CancelActivationEvent.
    # 
    #                         /—----------<-------\ 
    #  BeginDetectEvent -> DetectionOngoingEvent -> TriggerActivationEvent -> EndDetectEvent 
    #            /\                         /\                                            / 
    #              \---------------------> CancelActivationEvent ----------------------/
    input_events<native><public>(t:type) := class:
        (/Verse.org/Input/input_events:)Input_input_events_Variance<private>():tuple(t, t, t, t) = external {}

        # This input has met all required conditions and has successfully fired. Most of the time, you should bind to this event.
        #  Tuple payload: 0: the player generating this event
        #                 1: the value generated by the physical input
        TriggerActivationEvent<native><public>:listenable(tuple(player, t)) = external {}

        # This input has been canceled before activation. For example, if the key is released before a “Press and Hold” time threshold.
        #  Tuple payload: 0: the player generating this event
        #                 1: the value generated by the physical input
        #                 2: elapsed seconds since detection began
        CancelActivationEvent<native><public>:listenable(tuple(player, t, float)) = external {}

        # Detection has started for this input e.g. a required key is now held down. Note: TriggerActivationEvent may also occur this frame,
        #  but this event will always be fired first. BeginDetectEvent and EndDetectEvent will always fire, regardless of whether the input is
        #  successful or canceled.
        #  Tuple payload: 0: the player generating this event
        #                 1: the value generated by the physical input
        BeginDetectEvent<native><public>:listenable(tuple(player, t)) = external {}

        # Detection for this input is still being processed. For example, a time threshold may not be met.
        #  Tuple payload: 0: the player generating this event
        #                 1: the value generated by the physical input
        #                 2: elapsed seconds since detection began
        DetectionOngoingEvent<native><public>:listenable(tuple(player, t, float)) = external {}

        # Detection has finished e.g. no required keys are now down. Will always fire as a pair with BeginDetectEvent.
        #  Tuple payload: 0: the player generating this event
        #                 1: elapsed seconds since detection began
        EndDetectEvent<native><public>:listenable(tuple(player, float)) = external {}

    @available {MinUploadedAtFNVersion := 4400}
    @experimental
    # The phase of an input_action's evaluation lifecycle. Each input action progresses through these phases from BeginDetect to EndDetect. The names match the events on input_events:
    # 
    #                         /-----------<-------\ 
    #  BeginDetect -> DetectionOngoing -> TriggerActivation -> EndDetect 
    #            /\                         /\                                            / 
    #              \---------------------> CancelActivation ----------------------/
    input_evaluation_phase<native><public> := enum:
        # Detection has started - e.g. a required key was just pressed. Always fires once at the start of every lifecycle, regardless of whether the action ultimately triggers or is canceled.
        BeginDetect
        # Detection is in progress - fires every tick between BeginDetect and either TriggerActivation or CancelActivation. Useful for input that requires a hold duration or continuous sampling.
        DetectionOngoing
        # The input met all required conditions and successfully fired. This is the phase to bind to for most activation logic, such as Jump on press.
        TriggerActivation
        # The input was canceled before it could complete evaluation - e.g. a key was released before a Press and Hold time threshold was met.
        CancelActivation
        # Detection has finished. Always fires as the terminal phase of a lifecycle, paired with the original BeginDetect.
        EndDetect

    @available {MinUploadedAtFNVersion := 4400}
    @experimental
    # A scene event sent through the Scene Graph when an input_action changes state.
    #  * Value has the same type as the input_action that produced the event (logic, float or vector3). Handle the event by matching against logic_input_event, float_input_event or vector_input_event; a generic input_event(t) cannot be matched directly.
    #  * Override a component's OnReceive function to handle these events. Returning true consumes the event, which stops it propagating to lower-priority subscribers.
    input_event<native><public>(t:type) := class<epic_internal>(scene_event):
        (/Verse.org/Input/input_event:)Input_input_event_Variance<private>():tuple(t, t) = external {}

        # The player who caused this input event.
        Player<native><public>:player

        # The action whose state changed.
        Action<native><public>:input_action(t)

        # The value generated by the physical input during this evaluation phase. Meaningful for BeginDetect, DetectionOngoing, TriggerActivation and CancelActivation; zero for EndDetect.
        Value<native><public>:t

        # The evaluation phase that fired to produce this event.
        Phase<native><public>:input_evaluation_phase

        # Seconds since detection began. Meaningful for DetectionOngoing, CancelActivation and EndDetect; zero for BeginDetect and TriggerActivation.
        ElapsedSeconds<native><public>:float

    @available {MinUploadedAtFNVersion := 4400}
    @experimental
    # An input_event produced by a logic-valued input_action, such as a button press.
    logic_input_event<native><public> := class<epic_internal>(input_event(logic)):

    @available {MinUploadedAtFNVersion := 4400}
    @experimental
    # An input_event produced by a float-valued input_action, such as an analog trigger.
    float_input_event<native><public> := class<epic_internal>(input_event(float)):

    @available {MinUploadedAtFNVersion := 4400}
    @experimental
    # An input_event produced by a vector3-valued input_action, such as a movement axis.
    vector_input_event<native><public> := class<epic_internal>(input_event((/Verse.org/SpatialMath:)vector3)):

    @available {MinUploadedAtFNVersion := 4400}
    @experimental
    # Module import path: /Verse.org/Input/InputPriorities
    # Predefined priority bands for routing input events to Scene Graph subscribers. A higher priority receives events first and may consume them, stopping delivery to lower-priority subscribers. The bands are widely spaced because rationals are dense, so developers can slot custom priorities between the predefined values.
    InputPriorities<public> := module:
        # Highest priority, for example confirmation dialogs.
        Modal<public>:rational = external {}

        # Full-screen states such as pause, inventory, or shop.
        Menu<public>:rational = external {}

        # Overlays that coexist with the world, such as radial menus and quick-slots.
        HUD<public>:rational = external {}

        # Primary gameplay interaction. Lowest predefined priority.
        Game<public>:rational = external {}

    @available {MinUploadedAtFNVersion := 4000}
    # The per-player input manager. Get one for a player with 'GetPlayerInput', then use it to:   * Turn input mappings on or off for that player with 'AddInputMapping' / 'RemoveInputMapping'.   * Get the 'input_events' object for an 'input_action' with 'GetInputEvents', and subscribe to its events to react to that input. An input_action only generates events for a player while at least one input_mapping that references it is active on that player.
    player_input<native><public> := class:
        # Adds the given input_mapping to the player, enabling the input_actions within it to be processed and execute events.
        AddInputMapping<native><public>(InputMapping:input_mapping):void

        # Removes the given input_mapping from the player, which will disable the input_actions within it from being processed and prevent them from executing events.
        RemoveInputMapping<native><public>(InputMapping:input_mapping):void

        # Returns the input_events for this action. Subscribe during server setup; a handler marked <predicts> can also run on clients.
        GetInputEvents<native><public>(ActionToBind:input_action(t) where t:type):input_events(t)

        # The player's current preferred input method, updated when the player switches between keyboard/mouse, gamepad, or touch.
        var<internal> PreferredInputMethod<native><public>:input_method = external {}

        # The set of input devices currently available to the player, updated at runtime as devices connect or disconnect.
        var<internal> AvailableInputDevices<native><public>:available_input_devices = external {}

        @available {MinUploadedAtFNVersion := 4400}
        @experimental
        # Subscribes E to receive input_event scene events for this player's input actions. Delivery is in descending Priority order; entries with equal Priority receive events in subscription order. A component that returns true from its OnReceive consumes the event and stops delivery to lower-priority subscribers. See InputPriorities for the predefined priority bands.
        # The subscription lasts until it is cancelled. While E is not in the scene it receives no events; once it is back in the scene it receives them again, without subscribing again.
        Subscribe<public>(E:entity, Priority:rational)<transacts>:cancelable = external {}

        @available {MinUploadedAtFNVersion := 4400}
        @experimental
        # Enables InputMapping and the input_actions within it for evaluation. Each call is one hold on the mapping; it stays enabled until every hold is released. Canceling the returned cancelable releases this call's hold only. RemoveInputMapping does not release these holds.
        AddMapping<public>(InputMapping:input_mapping)<transacts>:cancelable = external {}

    @available {MinUploadedAtFNVersion := 4100}
    # Holds the world-space ray produced by deprojecting a viewport coordinate.
    deproject_results<native><public> := struct:
        # World space position of the camera (the ray's origin). This is the camera eye point, not the near plane — a trace starting here may intersect geometry between the camera and the near plane that is not visible on screen. Use collision filtering to ignore the player pawn, or advance the start point along Direction past the near clip distance.
        Origin<native>:(/Verse.org/SpatialMath:)vector3

        # Normalized world space direction vector of the ray, pointing from the camera through the given viewport coordinate into the scene.
        Direction<native>:(/Verse.org/SpatialMath:)vector3

    @available {MinUploadedAtFNVersion := 4100}
    # Transforms a 3D world position to viewport space coordinates in centimeters. Returns a vector3 where `Left` is the horizontal viewport coordinate (positive is rightward from the screen's top-left corner) and `Up` is the vertical viewport coordinate (positive is upward, so a point below the top of the screen has a negative `Up`). `Forward` is always 0 because viewport coordinates are 2D. Fails if the world position is behind the camera.
    (Player:player).ProjectWorldToViewport<native><public>(WorldPosition:(/Verse.org/SpatialMath:)vector3)<decides><reads>:(/Verse.org/SpatialMath:)vector3

    @available {MinUploadedAtFNVersion := 4100}
    # Transforms the given viewport space coordinates into 3D world origin and direction vectors. ViewportPosition is in centimeters: `Left` is the horizontal coordinate (positive rightward from the top-left corner) and `Up` is the vertical coordinate (positive upward, negative for points below the top of the screen). Only the `Left` and `Up` components are used; `Forward` is intentionally ignored because depth is unknown at the point of screen interaction — trace the returned ray against scene geometry to determine the world-space hit point at the correct depth.
    (Player:player).DeprojectViewportToWorld<native><public>(ViewportPosition:(/Verse.org/SpatialMath:)vector3)<reads>:deproject_results

    @available {MinUploadedAtFNVersion := 4000}
    # Module import path: /Verse.org/Input/UI
    # The module contains a set of Input Actions that are available in UI mode, given that they're bound to an interactive UI element.
    (/Verse.org/Input:)UI<public> := module:
        using {/Verse.org/SpatialMath}
        using {/Verse.org/Native}
        using {/Verse.org/Assets}
        @available {MinUploadedAtFNVersion := 4000}
        # MenuNavigationMapping includes the following actions with default key bindings:
        #   * NextTab: E/Gamepad Right Shoulder
        #   * PreviousTab: Q/Gamepad Left Shoulder
        #   * NextPage: C/Gamepad Right Trigger
        #   * PreviousPage: Z/Gamepad Left Trigger
        #   * Back: Escape/Gamepad Back Button
        MenuNavigationMapping<public>:input_mapping = external {}

        @available {MinUploadedAtFNVersion := 4000}
        NextTab<public>:input_action(logic) = external {}

        @available {MinUploadedAtFNVersion := 4000}
        PreviousTab<public>:input_action(logic) = external {}

        @available {MinUploadedAtFNVersion := 4000}
        NextPage<public>:input_action(logic) = external {}

        @available {MinUploadedAtFNVersion := 4000}
        PreviousPage<public>:input_action(logic) = external {}

        @available {MinUploadedAtFNVersion := 4030}
        Back<public>:input_action(logic) = external {}

        @available {MinUploadedAtFNVersion := 4000}
        # InventoryMenuMapping includes the following actions with default key bindings:
        #   * Use: F/Gamepad Face Button Top
        #   * Inspect: I/Gamepad Face Button Left
        #   * Sort: V/Gamepad Right Thumbstick Button
        #   * Drop: X/Gamepad Left Thumbstick Button
        InventoryMenuMapping<public>:input_mapping = external {}

        @available {MinUploadedAtFNVersion := 4000}
        Use<public>:input_action(logic) = external {}

        @available {MinUploadedAtFNVersion := 4000}
        Inspect<public>:input_action(logic) = external {}

        @available {MinUploadedAtFNVersion := 4000}
        Sort<public>:input_action(logic) = external {}

        @available {MinUploadedAtFNVersion := 4000}
        Drop<public>:input_action(logic) = external {}

        @available {MinUploadedAtFNVersion := 4000}
        # CraftingMenuMapping includes the following actions with default key bindings:
        #   * Craft: F/Gamepad Face Button Top
        #   * Inspect: I/Gamepad Face Button Left
        #   * Favorite: V/Gamepad Right Thumbstick Button
        #   * Scrap: X/Gamepad Left Thumbstick Button
        CraftingMenuMapping<public>:input_mapping = external {}

        @available {MinUploadedAtFNVersion := 4000}
        Craft<public>:input_action(logic) = external {}

        @available {MinUploadedAtFNVersion := 4000}
        Favorite<public>:input_action(logic) = external {}

        @available {MinUploadedAtFNVersion := 4000}
        Scrap<public>:input_action(logic) = external {}

        @available {MinUploadedAtFNVersion := 4000}
        # MapMenuMapping includes the following actions with default key bindings:
        #   * Track: F/Gamepad Face Button Top
        #   * PlaceMarker: P/Gamepad Face Button Left
        #   * Reset: R/Gamepad Left Thumbstick Button
        #   * ToggleView: V/Gamepad Right Thumbstick Button
        #   * ZoomIn: Z/Gamepad Left Trigger
        #   * ZoomOut: X/Gamepad Right Trigger
        MapMenuMapping<public>:input_mapping = external {}

        @available {MinUploadedAtFNVersion := 4000}
        Track<public>:input_action(logic) = external {}

        @available {MinUploadedAtFNVersion := 4000}
        Reset<public>:input_action(logic) = external {}

        @available {MinUploadedAtFNVersion := 4000}
        PlaceMarker<public>:input_action(logic) = external {}

        @available {MinUploadedAtFNVersion := 4000}
        ToggleView<public>:input_action(logic) = external {}

        @available {MinUploadedAtFNVersion := 4000}
        ZoomIn<public>:input_action(logic) = external {}

        @available {MinUploadedAtFNVersion := 4000}
        ZoomOut<public>:input_action(logic) = external {}

        @available {MinUploadedAtFNVersion := 4100}
        TouchMapping<public>:input_mapping = external {}

        @available {MinUploadedAtFNVersion := 4100}
        PointerSelect<public>:input_action((/Verse.org/SpatialMath:)vector3) = external {}

        @available {MinUploadedAtFNVersion := 4120}
        PointerZoom<public>:input_action((/Verse.org/SpatialMath:)vector3) = external {}

        @available {MinUploadedAtFNVersion := 4310}
        @experimental
        PointerRotate<public>:input_action((/Verse.org/SpatialMath:)vector3) = external {}
Chat<public> := module:
    # Verse path: /Verse.org/Chat
    using {/Verse.org/SceneGraph}
    using {/Verse.org/Simulation}
    using {/Verse.org/Colors}
    using {/Verse.org/Native}
    using {/Verse.org/AgentGroup}
    @available {MinUploadedAtFNVersion := 4000}
    chat_channel<native><public>(member_info:subtype(member_info_interface)) := class<unique><abstract><internal>(enableable):
        (/Verse.org/Chat/chat_channel:)Chat_chat_channel_Variance<private>():tuple(member_info) = external {}

        Name<public>:message

        @available {MinUploadedAtFNVersion := 4000}
        Group<public>:agent_group_interface(member_info)

        Enable<override>():void = external {}

        Disable<override>():void = external {}

        IsEnabled<override>()<transacts><decides>:void = external {}

    @available {MinUploadedAtFNVersion := 4000}
    # Used to specify permissions and other settings for a voice_channel.
    has_voice_member_info<native><public> := interface(member_info_interface):
        # Determines if the participant can send voice messages to the channel.
        # If false, the participant can still hear those who are broadcasting and see users in the social overlay panel.
        var CanBroadcast<public>:logic = external {}

    @available {MinUploadedAtFNVersion := 4240}
    # Used to specify permissions and other settings for a `text_channel`.
    has_text_member_info<native><public> := interface(member_info_interface):
        # Determines if the participant can send text messages to the channel.
        # If false, the participant can still see users and messages in the text chat widget.
        var CanSend<public>:logic = external {}

        # The text styling for this participant in the channel.
        # If false, `MessageStyle` as defined by the channel is used.
        var MessageStyle<public>:?text_message_style = external {}

    @available {MinUploadedAtFNVersion := 4240}
    # Defines text message styling for text messages in a `text_channel`.
    # Only affects new messages.
    text_message_style<native><public> := class<concrete>:
        # The text color of messages sent to the chat feed.
        TextColor<native><public>:color = external {}

        # A message printed after a user's name in the chat feed.
        # This message is always wrapped in square brackets "[]".
        # If false, no extra message is added to the message.
        # For example, in the message "Jonesy [Tilted Towers]: gg", the text "Tilted Towers" would be the message provided here.
        ContextMessage<native><public>:?message = external {}

    @available {MinUploadedAtFNVersion := 4000}
    # A `voice_channel` defines a group of agents who can communicate via voice chat.
    # An agent can be a member of more than one `voice_channel`.Voice channels can accommodate 80 members of the channel's `Group`. Agents beyond this limit are not included in the chat.A chat participant in a `voice_channel` may be restricted from voice chat based on parental controls and/or user settings.
    voice_channel<native><public>(member_info:subtype(has_voice_member_info)) := class<final>(chat_channel(member_info)):
        @available {MinUploadedAtFNVersion := 4210}
        (/Verse.org/Chat/voice_channel:)Chat_voice_channel_Variance_Inherited<private>():tuple(member_info) = external {}

        (/Verse.org/Chat/voice_channel:)Chat_voice_channel_Variance<private>(:member_info, :member_info, :member_info):tuple() = external {}

        # Allows users to communicate on the channel.
        Enable<override><native>():void

        # Disables users from communicating on the channel.
        Disable<override><native>():void

        # Returns if any user can communicate on the channel.
        IsEnabled<override><native>()<transacts><decides>:void

        @available {MinUploadedAtFNVersion := 4220}
        # Checks to see if a given member is speaking on the `voice_channel`.
        # Fails if the agent is not a member of the channel, or is not currently speaking.
        IsMemberSpeaking<native><public>(Agent:agent)<decides><reads>:void

        @available {MinUploadedAtFNVersion := 4220}
        # Signalled when a member of this channel starts speaking on it.
        # Returns a subscribable with a payload of the speaking `agent`.
        BeginBroadcastEvent<public>():listenable(agent) = external {}

        @available {MinUploadedAtFNVersion := 4220}
        # Signalled when a member of this channel stops speaking on it.
        # Returns a subscribable with a payload of the `agent` that stopped speaking.
        EndBroadcastEvent<public>():listenable(agent) = external {}

        @available {MinUploadedAtFNVersion := 4220}
        # Signalled when a member's `CanBroadcast` changes while they hold one of the channel's slots.
        # Returns a subscribable with a payload of the member and their new `CanBroadcast` value.
        CanBroadcastChangeEvent<public>():listenable(tuple(agent, logic)) = external {}

    @available {MinUploadedAtFNVersion := 4240}
    # A `text_channel` defines a group of agents who can communicate via text chat.
    # An agent can be a member of more than one `text_channel`.
    # Text channels can accommodate 100 members of the channel's `Group`. Agents beyond this limit are not included in the chat.
    # A chat participant in a `text_channel` may be restricted from text chat based on parental controls and/or user settings.
    text_channel<native><public>(member_info:subtype(has_text_member_info)) := class<final>(chat_channel(member_info)):
        @available {MinUploadedAtFNVersion := 4210}
        (/Verse.org/Chat/text_channel:)Chat_text_channel_Variance_Inherited<private>():tuple(member_info) = external {}

        (/Verse.org/Chat/text_channel:)Chat_text_channel_Variance<private>(:member_info, :member_info, :member_info):tuple() = external {}

        # The color of system and platform messages sent to the chat feed.
        # For example, when a user starts writing to a chat channel, a system message tells them so, "Now chatting in Team Red."
        var SystemMessageColor<public>:color = external {}

        # Message color and name presentation for the channel.
        # A member carrying their own `MessageStyle` overrides this one.
        var MessageStyle<public>:text_message_style = external {}

        # Allows users to communicate on the channel.
        Enable<override><native>():void

        # Disables users from communicating on the channel.
        Disable<override><native>():void

        # Returns if any user can communicate on the channel.
        IsEnabled<override><native>()<transacts><decides>:void

    @available {MinUploadedAtFNVersion := 4000}
    # Returns the `voice_channel`s registered on the simulation this `entity` belongs to
    (Entity:entity).GetVoiceChannels<native><public>()<reads>:[]voice_channel(has_voice_member_info)

    @available {MinUploadedAtFNVersion := 4240}
    # Returns the `text_channel`s registered on the simulation this `entity` belongs to
    (Entity:entity).GetTextChannels<native><public>()<reads>:[]text_channel(has_text_member_info)

    @available {MinUploadedAtFNVersion := 4000}
    # Registers a `chat_channel` to the simulation this `entity` belongs to.
    # Fails if the channel's `agent_group` already has more members than the channel type's limit.
    # * Voice Chat Max Size = 80 participants.
    # * Text Chat Max Size = 100 participants.
    (Entity:entity where MemberInfo:subtype(member_info_interface)).AddChatChannel<native><public>(Channel:chat_channel(MemberInfo)):result(void, add_channel_error)

    @available {MinUploadedAtFNVersion := 4000}
    # Deregisters a `chat_channel` from the simulation this `entity` belongs to.
    (Entity:entity where MemberInfo:subtype(member_info_interface)).RemoveChatChannel<native><public>(Channel:chat_channel(MemberInfo)):result(void, remove_channel_error)

    @available {MinUploadedAtFNVersion := 4000}
    # Error returned when a channel cannot be added via the `AddChatChannel` function.
    add_channel_error<public> := class<computes>:

    @available {MinUploadedAtFNVersion := 4000}
    # Error returned when a channel cannot be removed via the `RemoveChatChannel` function.
    remove_channel_error<public> := class<computes>:

Perception<public> := module:
    # Verse path: /Verse.org/Perception
    using {/Verse.org/Simulation}
    using {/Verse.org/Simulation/Tags}
    using {/Verse.org/SpatialMath}
    using {/Verse.org/Native}
    using {/Verse.org/SceneGraph}
    @available {MinUploadedAtFNVersion := 4300}
    @experimental
    # Common fields on every sense detection event.
    sense_detection_event<public> := class(scene_event):
        # The entity this perception attributes to.
        DetectedEntity<public>:entity_handle

        # Whether this event begins, ends, or is a single instant detection.
        DetectionState<public>:sense_detection_state

    @available {MinUploadedAtFNVersion := 4300}
    @experimental
    # Detection lifecycle stage carried on every perception event.
    sense_detection_state<native><public> := enum<open>:
        # Continuous detection begins.
        Active
        # Continuous detection ends.
        Inactive
        # A single fire-and-done detection with no begin/end pairing.
        Instant

    @available {MinUploadedAtFNVersion := 4310}
    @experimental
    # Hearing perception data.
    hearing_data<public> := class<castable>:
        # Loudness at the source, in decibels.
        Loudness<public>:float

        # Global position the sound came from, at observation time.
        Position<public>:(/Verse.org/SpatialMath:)vector3 = external {}

        # Tags classifying this sound.
        SoundTags<public>:[]tag = external {}

    @available {MinUploadedAtFNVersion := 4310}
    @experimental
    # Predicate invoked per `hearing_detection_event`.
    # The event is delivered to the subscriber only when the filter succeeds.
    hearing_filter<public> := type {_(:hearing_detection_event)<decides><reads>:void}

    @available {MinUploadedAtFNVersion := 4310}
    @experimental
    # Marks an entity as something that can be heard.
    hearing_emitter_component<native><public> := class<final_super>(component, spatial_sense_emitter):
        # Whether passive emission is active.
        # When true, this emitter is discoverable by hearing detectors via its passive channel.
        # Emit pulses are unaffected.
        var PassiveEmissionEnabled<public>:logic = external {}

        @editable
        # Passive Loudness at the source, in decibels.
        var PassiveEmissionLoudness<public>:float

        @editable
        # Passive emission Tags applied to this emitter's sound.
        var PassiveEmissionSoundTags<public>:[]tag = external {}

        OnBeginSimulation<override>():void = external {}

        OnEndSimulation<override>():void = external {}

        # Returns the entity this emitter attributes perceptions to.
        # Override for dynamic attribution.
        # Defaults to the emitter's own entity.
        GetRepresentedEntity<public>()<transacts>:entity_handle = external {}

        # Returns this emitter's passive hearing_data.
        GetPassiveHearingData<public>()<transacts>:hearing_data = external {}

        # Fires a one-shot hearing_detection_event with DetectionState = Instant to overlapping detectors, carrying the given SenseData.
        # Fires regardless of PassiveEmissionEnabled.
        Emit<public>(SenseData:hearing_data):void = external {}

    @available {MinUploadedAtFNVersion := 4310}
    @experimental
    # Marks an entity as something that can hear.
    hearing_detector_component<native><public> := class<final_super>(component, spatial_sense_detector):
        # The emitter type this detector pairs with.
        EmitterType<override>:castable_subtype(spatial_sense_emitter) = external {}

        OnSimulate<override>()<suspends>:void = external {}

        OnEndSimulation<override>():void = external {}

        OnBeginSimulation<override>():void = external {}

        # Subscribes Receiver to hearing events.
        # When a `hearing_detection_event` from this detector passes Filter, it is sent down to Receiver.
        # Cancel the returned cancelable to unsubscribe.
        Subscribe<public>(Receiver:entity, Filter:hearing_filter)<transacts>:cancelable = external {}

        OnSpatialChange<override>(Emitter:spatial_sense_emitter, State:sense_detection_state)<transacts>:void = external {}

    @available {MinUploadedAtFNVersion := 4310}
    @experimental
    # Handle to a `hearing_detector_component`. Use to read the current `hearing_data` for an emitter during an active detection.
    hearing_detector_handle<public> := class<computes><final><epic_internal>(component_handle(hearing_detector_component)):
        # Returns the current hearing_data for the given emitter as heard by this detector.
        # Fails if the detector is not currently detecting the given emitter.
        GetCurrentHearingData<public>(Emitter:component_handle(hearing_emitter_component))<transacts><decides>:hearing_data = external {}

    @available {MinUploadedAtFNVersion := 4310}
    @experimental
    # Perception event for Hearing.
    hearing_detection_event<public> := class(sense_detection_event):
        # The `hearing_emitter_component` that produced this detection.
        Emitter<public>:component_handle(hearing_emitter_component)

        # The `hearing_detector_component` that observed this detection.
        Detector<public>:hearing_detector_handle

        # Active or Inactive for passive audible sources.
        # Instant for one-shot pulses fired via Emit.
        DetectionState<override>:sense_detection_state

        # Snapshot of the hearing_data at event time.
        HearingData<public>:hearing_data

    @available {MinUploadedAtFNVersion := 4310}
    @experimental
    # Sight perception data.
    sight_data<public> := class<castable>:
        # Perceived clarity of the entity from `0.0` (invisible) to `1.0` (fully clear).
        Clarity<public>:float = external {}

        # Global position of the represented entity when the event was delivered.
        Position<public>:(/Verse.org/SpatialMath:)vector3 = external {}

        # Global position of the detector when the event was delivered.
        DetectorPosition<public>:(/Verse.org/SpatialMath:)vector3 = external {}

    @available {MinUploadedAtFNVersion := 4310}
    @experimental
    # Predicate invoked per sight_detection_event. The event is delivered to the subscriber only when the filter succeeds.
    sight_filter<public> := type {_(:sight_detection_event)<decides><reads>:void}

    @available {MinUploadedAtFNVersion := 4310}
    @experimental
    # Marks an entity as something that can be seen.
    sight_emitter_component<native><public> := class<final_super>(component):
        # Points on the entity whose visibility determines the entity's visibility.
        # The entity is perceived while any of these points are visible and its transform is inside the detector's cone.
        # An empty array defaults to a single point at the attached entity's transform.
        var VisibilityPoints<public>:[]origin = external {}

        # Whether this emitter is currently perceivable by sight detectors. Set to false to suppress passive detection.
        var PassiveEmissionEnabled<public>:logic = external {}

        OnBeginSimulation<override>():void = external {}

        OnEndSimulation<override>():void = external {}

        # Returns the entity this emitter attributes perceptions to.
        # Override for dynamic attribution, e.g. a held weapon attributing to its wielder.
        # Defaults to the entity this emitter is attached to.
        GetRepresentedEntity<public>()<transacts>:entity_handle = external {}

        # Returns this emitter's current sight_data, evaluated from the given detector position.
        GetSightData<public>(DetectorPosition:(/Verse.org/SpatialMath:)vector3)<transacts>:sight_data = external {}

    @available {MinUploadedAtFNVersion := 4310}
    @experimental
    # Marks an entity as something that can see.
    # HalfAngle, Range, and NearClipRadius together define the sight cone, aligned along the entity's Forward axis.
    sight_detector_component<native><public> := class<final_super>(component):
        @editable
        # Cone half-angle in radians. Clamped between `0.0` and `pi`.
        var HalfAngle<native><public>:float

        @editable
        # Cone length in centimeters.
        var Range<native><public>:float

        @editable
        # Additional radians beyond HalfAngle before an Active detection transitions to Inactive.
        var HysteresisAngle<native><public>:float = external {}

        @editable
        # Additional centimeters beyond Range before an Active detection transitions to Inactive.
        var HysteresisRange<native><public>:float = external {}

        @editable
        # Radius in centimeters around the sensor within which emitters are not perceived.
        var NearClipRadius<native><public>:float = external {}

        OnBeginSimulation<override>():void = external {}

        OnSimulate<override>()<suspends>:void = external {}

        OnEndSimulation<override>():void = external {}

        # Subscribes Receiver to sight events.
        # When a `sight_detection_event` from this detector passes Filter, it is sent down to Receiver.
        # Cancel the returned cancelable to unsubscribe.
        Subscribe<public>(Receiver:entity, Filter:sight_filter)<transacts>:cancelable = external {}

    @available {MinUploadedAtFNVersion := 4310}
    @experimental
    # Handle to a `sight_detector_component`. Use to read the current sight_data for an emitter during an active detection.
    sight_detector_handle<public> := class<computes><final><epic_internal>(component_handle(sight_detector_component)):
        # Returns the current sight_data for the given emitter as seen by this detector.
        # Fails if the detector is not currently detecting the given emitter.
        GetCurrentSightData<public>(Emitter:component_handle(sight_emitter_component))<transacts><decides>:sight_data = external {}

    @available {MinUploadedAtFNVersion := 4310}
    @experimental
    # Perception event for Sight.
    sight_detection_event<public> := class(sense_detection_event):
        # The `sight_emitter_component` that produced this detection.
        Emitter<public>:component_handle(sight_emitter_component)

        # The `sight_detector_component` that observed this detection.
        Detector<public>:sight_detector_handle

        # The entity this perception attributes to.
        DetectedEntity<override>:entity_handle

        # The detection state at event time.
        DetectionState<override>:sense_detection_state

        # Snapshot of the sight_data at event time.
        SightData<public>:sight_data

    @available {MinUploadedAtFNVersion := 4310}
    @experimental
    # Paired with a `spatial_sense_detector`, implement this interface on a `component` to mark it as a sense emitter.
    # Emits as a point at the entity's transform. A `mesh_component` can be added to the entity to define an emission volume.
    # An emitter is detected when either an emitter is inside a detector's volume or a detector is inside an emitter's volume.
    spatial_sense_emitter<native><public> := interface:
        # Enrolls this emitter in the spatial perception system so detectors can find it. Fails if the implementer is not a `component`, or is already enrolled. Cancel the returned cancelable to unenroll.
        RegisterEmitter<final><public>()<transacts><decides>:cancelable = external {}

    @available {MinUploadedAtFNVersion := 4310}
    @experimental
    # Paired with a `spatial_sense_emitter`, implement this interface on a `component` to mark it as a sense detector. Detects from a point at the entity's transform.
    # A `mesh_component` can be added to the entity to define a detection volume.
    # A detector detects a sense when either an emitter is inside a detector's volume or a detector is inside an emitter's volume.
    # On detection, `OnSpatialChange` is invoked.
    spatial_sense_detector<native><public> := interface:
        # The emitter type this detector pairs with.
        EmitterType<public>:castable_subtype(spatial_sense_emitter)

        # Enrolls this detector in the perception system so it can perceive emitters. Fails if the implementer is not a `component`, or is already enrolled. Cancel the returned cancelable to unenroll.
        RegisterDetector<final><public>()<transacts><decides>:cancelable = external {}

        # Fires on overlap changes between this detector and a paired emitter.
        OnSpatialChange<native_callable><protected>(Emitter:spatial_sense_emitter, State:sense_detection_state)<transacts>:void = external {}

    @available {MinUploadedAtFNVersion := 4300}
    @experimental
    # Touch perception data. Carries the underlying collision_hit verbatim so consumers get impulse, contact location, normal, other-entity reference, and any other collision fields the platform exposes.
    touch_data<public> := class<castable>:
        # The collision hit that produced this detection.
        Hit<public>:collision_hit

    @available {MinUploadedAtFNVersion := 4300}
    @experimental
    # Predicate invoked per touch_detection_event; deciding delivers the event to the subscriber.
    touch_filter<public> := type {_(:touch_detection_event)<decides><reads>:void}

    @available {MinUploadedAtFNVersion := 4300}
    @experimental
    # Marks an entity as something that can be touched. Placement matters: collisions look upward through the scene graph from the colliding entity to find the nearest ancestor bearing a touch_emitter_component; a collision with no touch_emitter anywhere in the ancestry fires no event.
    touch_emitter_component<public> := class<final_super>(component):
        # The entity this emitter attributes perceptions to. Defaults to the emitter's own entity; override for dynamic attribution.
        GetRepresentedEntity<public>()<transacts>:entity_handle = external {}

        OnRemovingFromScene<override>():void = external {}

    @available {MinUploadedAtFNVersion := 4300}
    @experimental
    # Marks an entity as something that perceives touch. Sources collision events from its Meshes. The detector defers subscribing to those mesh events until it has at least one subscriber, and tears the subscriptions down when the last subscriber cancels.
    touch_detector_component<public> := class<final_super>(component):
        @editable
        # Mesh components whose collision events feed this detector. Multiple meshes suit entities like vehicles with many collision-participating meshes but one touch listener. Left empty, the detector uses a mesh_component on its own entity at simulation start.
        var<private> Meshes<public>:[]mesh_component = external {}

        OnBeginSimulation<override>():void = external {}

        OnSimulate<override>()<suspends>:void = external {}

        OnEndSimulation<override>():void = external {}

        # Subscribe Receiver to touch events from this detector. Filter runs against each event; deciding delivers to Receiver.OnReceive (via SendDown). Cancel the returned cancelable to unsubscribe. On the first subscriber the detector wires up its mesh collision listeners.
        Subscribe<public>(Receiver:entity, Filter:touch_filter)<transacts>:cancelable = external {}

        # Add mesh components to the detector's collision-event sources. If the detector currently has active subscribers, the collision listeners are re-wired immediately to include the new meshes.
        AddMeshComponents<public>(NewMeshes:[]mesh_component)<transacts>:void = external {}

        # Remove mesh components from the detector's collision-event sources. If the detector currently has active subscribers, the collision listeners are re-wired to drop the removed meshes.
        RemoveMeshComponents<public>(TargetMeshes:[]mesh_component)<transacts>:void = external {}

    @available {MinUploadedAtFNVersion := 4300}
    @experimental
    # Handle to a `touch_detector_component`.
    touch_detector_handle<public> := class<computes><final><epic_internal>(component_handle(touch_detector_component)):
        # Return the latest touch_data cached for Emitter. Succeeds while the detector has an open contact with it, fails otherwise. Refreshed on every continuing-collide signal.
        GetCurrentTouchData<public>(Emitter:component_handle(touch_emitter_component))<transacts><decides>:touch_data = external {}

    @available {MinUploadedAtFNVersion := 4300}
    @experimental
    # Touch perception event. DetectionState is Active on the first mesh_part contact with an emitter, Inactive when the last separates. TouchData is a snapshot fixed at the transition; for values tracking the ongoing contact call Detector.GetCurrentTouchData during Active. Cast an incoming scene_event via touch_detection_event[E] for typed access.
    touch_detection_event<public> := class(sense_detection_event):
        # The emitter that was touched.
        Emitter<public>:component_handle(touch_emitter_component)

        # The detector that felt the touch.
        Detector<public>:touch_detector_handle

        # Active or Inactive; touch is continuous and never emits Instant.
        DetectionState<override>:sense_detection_state

        # Snapshot of the contact for this transition.
        TouchData<public>:touch_data

