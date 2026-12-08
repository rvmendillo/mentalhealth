import Foundation

/// A guide to a kind of person: traits, habits, and lifestyle, read through Scripture and research.
public struct GuideSection: Equatable, Sendable, Identifiable {
    public struct Trait: Equatable, Sendable, Identifiable {
        public let title: String
        public let detail: String
        public var id: String { title }
    }

    public let id: String
    public let title: String
    public let subtitle: String
    public let symbol: String
    public let overview: String
    /// An honest statement of what the evidence does and does not show.
    public let evidenceNote: String
    public let characteristics: [Trait]
    public let healthyHabits: [Trait]
    public let lifestyle: [String]
    public let watchOutFor: [String]
    public let inChrist: String
    /// Verified affirmations (ids in the content library), sourced in Christ.
    public let affirmationIDs: [String]
    public let citations: [String]
}

public enum CharacterGuide {
    public static let sections: [GuideSection] = [highlySensitive, highCharacter, radiantPresence]

    public static func section(id: String) -> GuideSection? { sections.first { $0.id == id } }

    public static let highlySensitive = GuideSection(
        id: "highly-sensitive",
        title: "Highly sensitive people",
        subtitle: "Deep processing, deep feeling",
        symbol: "waveform.path",
        overview: "Sensory processing sensitivity is a normal, inborn temperament trait, not a disorder. Estimates range from about 15% to 30% of people. They notice more, feel deeply, and are affected more by their surroundings — for better and for worse.",
        evidenceNote: "Supported by research on sensory processing sensitivity and environmental sensitivity (Aron & Aron, 1997; Greven et al., 2019; Pluess, 2015). Sensitive people tend to struggle more in harsh environments and flourish more in supportive ones.",
        characteristics: [
            .init(title: "Depth of processing", detail: "Thinks things through, reflects before acting, and notices meaning and connections."),
            .init(title: "Overstimulation", detail: "Crowds, noise, rushing, and long busy days drain them faster than others."),
            .init(title: "Emotional reactivity and empathy", detail: "Feels joy and sorrow intensely and senses what others feel."),
            .init(title: "Sensing subtleties", detail: "Notices small details: tone of voice, light, beauty, changes in a room."),
            .init(title: "Conscientiousness", detail: "Cares about doing right and dislikes letting people down."),
        ],
        healthyHabits: [
            .init(title: "Planned downtime", detail: "Build quiet margins into each day, the way Christ withdrew to solitary places to pray."),
            .init(title: "Gentle boundaries", detail: "Say no kindly. Limit noise, news, and screens when you're full."),
            .init(title: "Protect sleep", detail: "A regular schedule and a wind-down routine matter even more for sensitive nervous systems."),
            .init(title: "Slow breathing", detail: "Breath prayer and long exhales calm an overstimulated body."),
            .init(title: "Nature and beauty", detail: "Time outdoors, music, and art restore sensitive people quickly."),
            .init(title: "Channel empathy", detail: "Care for others without carrying what is Almighty God's to carry."),
        ],
        lifestyle: [
            "Mornings that start slowly, with Scripture before notifications",
            "Fewer, deeper friendships with safe people",
            "Work with some quiet focus time and clear expectations",
            "Regular Sabbath rest and recovery after big events",
            "Creative outlets: writing, music, art, or gardening",
        ],
        watchOutFor: [
            "Absorbing others' moods and mistaking them for your own",
            "People-pleasing and over-responsibility",
            "Calling yourself “too much” or “too sensitive” — sensitivity is a gift to steward",
            "Burnout from saying yes to everything",
        ],
        inChrist: "Christ noticed the woman who touched His cloak, wept at His friend's tomb, and withdrew to rest and pray. Sensitivity is not weakness; it can be a way Almighty God made you to notice and love. Your strength doesn't come from becoming less sensitive, but from Christ, who carries what you cannot.",
        affirmationIDs: ["rest-matthew-11-28", "rest-psalm-46-10", "identity-psalm-139-14", "peace-philippians-4-7", "comfort-2corinthians-1-3-4", "rest-psalm-55-22"],
        citations: ["aron1997", "greven2019", "pluess2015"])

    public static let highCharacter = GuideSection(
        id: "high-character",
        title: "People of high character",
        subtitle: "Integrity, love, and humility",
        symbol: "checkmark.seal",
        overview: "What people often call “high-quality” people are people of good character: honest, kind, humble, faithful, and self-controlled. Scripture calls this the fruit of the Spirit (Galatians 5:22–23), and research on character strengths finds that traits like gratitude, hope, love, and curiosity are closely linked to life satisfaction.",
        evidenceNote: "Research on character strengths (Peterson & Seligman, 2004; Park, Peterson & Seligman, 2004) links strengths such as gratitude, hope, zest, curiosity, and love with greater well-being. Character grows through practice; it is not fixed.",
        characteristics: [
            .init(title: "Integrity", detail: "The same person in private as in public; keeps promises."),
            .init(title: "Humility", detail: "Secure enough to admit mistakes, celebrate others, and keep learning."),
            .init(title: "Kindness and generosity", detail: "Notices people others overlook and gives without keeping score."),
            .init(title: "Self-control", detail: "Can pause between a feeling and a reaction."),
            .init(title: "Gratitude", detail: "Notices grace and says thank you."),
            .init(title: "Faithfulness", detail: "Shows up consistently in small things over long seasons."),
        ],
        healthyHabits: [
            .init(title: "Keep small promises", detail: "Integrity is built in ordinary moments."),
            .init(title: "Confess quickly", detail: "Own mistakes, make amends, and receive grace."),
            .init(title: "Serve someone daily", detail: "Small, hidden acts of kindness shape the heart."),
            .init(title: "Practice gratitude", detail: "Name Almighty God's kindness every day."),
            .init(title: "Choose your input", detail: "Fill your mind with what is true and good (Philippians 4:8)."),
            .init(title: "Stay accountable", detail: "Invite a trusted friend to speak honestly into your life."),
        ],
        lifestyle: [
            "Simple, honest finances and generosity",
            "Rhythms of prayer, Scripture, and worship with others",
            "Healthy friendships that sharpen and encourage",
            "Work done well, as for Christ",
            "Rest that trusts Almighty God rather than proving worth",
        ],
        watchOutFor: [
            "Perfectionism disguised as high standards",
            "Judging others who seem less disciplined",
            "Building identity on performance instead of grace",
        ],
        inChrist: "Character is fruit, not a trophy. It grows as we abide in Christ, the vine. Your worth doesn't depend on how good your character is — you are loved first — but His Spirit patiently grows love, joy, peace, patience, kindness, goodness, faithfulness, gentleness, and self-control in you.",
        affirmationIDs: ["purpose-philippians-1-6", "strength-philippians-4-13", "renewal-philippians-4-8", "purpose-romans-12-6", "forgiveness-ephesians-4-32", "purpose-galatians-6-9"],
        citations: ["peterson2004", "park2004"])

    public static let radiantPresence = GuideSection(
        id: "radiant-presence",
        title: "“High vibration” and aura",
        subtitle: "A radiant presence, honestly explained",
        symbol: "sun.max",
        overview: "People sometimes describe someone as having a “high vibration” or a bright “aura”: their presence feels peaceful, warm, and joyful. There is no scientific evidence that people give off measurable vibrations or auras. But the experience people are describing is real and well studied: emotions and moods spread between people, and Scripture describes believers as light in the world.",
        evidenceNote: "Studies of emotional contagion show we unconsciously mirror the expressions and moods of those around us (Hatfield, Cacioppo & Rapson, 1993), and happiness spreads through social networks (Fowler & Christakis, 2008). Claims about measurable auras or personal “frequencies” are not supported by evidence, so this guide focuses on what is real.",
        characteristics: [
            .init(title: "Peace that steadies others", detail: "Calm in a crisis, so others calm down too."),
            .init(title: "Warmth and attention", detail: "Makes people feel seen, listened to, and welcome."),
            .init(title: "Joy without denial", detail: "Hopeful and glad, yet honest about pain."),
            .init(title: "Gentle speech", detail: "Words that build up rather than tear down."),
            .init(title: "Generosity", detail: "Gives time, encouragement, and help freely."),
        ],
        healthyHabits: [
            .init(title: "Start with Almighty God, not your phone", detail: "Let your first input of the day be Scripture and prayer."),
            .init(title: "Practice gratitude", detail: "Gratitude shifts attention toward grace and lifts mood."),
            .init(title: "Care for your body", detail: "Sleep, movement, and nourishing food make warmth easier to sustain."),
            .init(title: "Choose what you absorb", detail: "Spend time with encouraging people; limit cynical content."),
            .init(title: "Bless others", detail: "Encourage someone every day — joy grows when shared."),
            .init(title: "Rest and recover", detail: "Even the brightest people need Sabbath."),
        ],
        lifestyle: [
            "Unhurried mornings and a daily gratitude practice",
            "Regular time outdoors and in worship with others",
            "Saying no to drama and gossip",
            "Margin in the schedule to notice people",
        ],
        watchOutFor: [
            "Forced positivity that ignores real pain",
            "Believing you must always “keep your vibration high” — your worth doesn't rise and fall with your mood",
            "Practices that seek power from sources other than Almighty God",
        ],
        inChrist: "Scripture's picture is not of energy we generate, but of light we reflect. Those who look to Almighty God are radiant (Psalm 34:5), and Christ says, “You are the light of the world.” The source is Him — on hard days, too.",
        affirmationIDs: ["purpose-matthew-5-14", "joy-psalm-34-5", "joy-john-15-11", "hope-romans-15-13", "joy-nehemiah-8-10", "connection-1thessalonians-5-11"],
        citations: ["hatfield1993", "fowler2008"])

    /// What the three portraits share.
    public static let synthesis: [GuideSection.Trait] = [
        .init(title: "Rooted, not self-made", detail: "Sensitivity, character, and radiance all flourish when their source is Christ rather than self-effort."),
        .init(title: "Rhythms of rest", detail: "Each needs margin: sleep, Sabbath, solitude, and slow mornings."),
        .init(title: "Attention to what is good", detail: "Each grows by choosing what to dwell on and whom to be with."),
        .init(title: "Love expressed", detail: "Each ends in noticing and serving others."),
        .init(title: "Grace for weakness", detail: "Each is honest about limits. Almighty God's grace is sufficient in weakness."),
    ]
}
