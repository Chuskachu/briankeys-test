import UIKit

/// BrianKeys — Brian's own keyboard, built with him, for his thumbs.
///
/// Design rules, from Brian's pain-point map:
/// - Big, clearly separated keys for wide thumb contact patches.
/// - Spanish QWERTY; Ñ lives on long-press N (Brian's call — no Ñ key).
///   Accents and digits also live on long-press (a big variants strip
///   appears at the top — no tiny floating popups).
/// - Haptics were our road to "feeling" the keys (Brian's insight), but
///   v0.2 REMOVES them from every key except the space bar (Brian's
///   call): a pulse lands AFTER the touch, and at his speed the brain
///   reads that delay as a slow keyboard. Space keeps its heavy DOUBLE
///   pulse — the one key he always felt, and the one that matters.
/// - Version scheme (Brian, 2026-11-12): v0.2, v0.3, v0.4… —
///   "para números enteros no estamos".
/// - Return key is buffered: a dead gap before it + its own colour,
///   because Brian kept hitting it when aiming for space or delete.
/// - NO autocorrect, ever. The keyboard inserts exactly what he taps;
///   the suggestion bar only OFFERS completions — tapping one is his
///   choice, nothing is ever forced (V1.7, Phase 2 pulled forward).
/// - Shift: tap = one capital, double-tap = caps lock, auto-on after ". ".
///
/// Input model (V1.5–V1.7): letters commit on touch DOWN (touch-up lost
/// too many letters at Brian's speed), and V1.7 adds a proximity rescue:
/// a touch that begins in the dead gap BETWEEN keys is assigned by the
/// view controller to the nearest typing key — there are no dead zones.
/// Dangerous keys (return, delete, shift, mode) are NEVER assigned by
/// proximity; they only fire on a direct hit.
///
/// v0.59i (Brian's call, 2026-12-05): slide-commit (V1.6 drag-typing)
/// and glide typing (v0.23, the FlorisBoard classifier port) are
/// REMOVED — MyKeys is a tap-typing keyboard; the corrector, not the
/// slide, is the differentiator. Dragging types nothing; the
/// proximity rescue (a tap feature) stays.

private class KeyButton: UIButton {
    enum Haptic { case lightKey, heavySpace, rigidDelete, mediumReturn, select }
    var variants: [String] = []
    var isShiftKey = false
    var isDeleteKey = false
    var isSpaceKey = false
    var haptic: Haptic = .lightKey
    var hitExpand: CGFloat = 0
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        guard hitExpand > 0 else { return super.point(inside: point, with: event) }
        return bounds.insetBy(dx: -hitExpand, dy: 0).contains(point)
    }

    /// v0.9: a space-bar trackpad session is walking the cursor (set
    /// by the VC); while it runs, touches must not flick.
    static var trackpadMode = false
    /// v0.2: window frames cached at layout time (see touchesMoved).
    static var frameCache: [ObjectIdentifier: CGRect] = [:]

    // v0.5 (Brian): flick DOWN on the space bar = Enter (the Return key
    // is gone; the bar runs to the right edge where his thumb lands).
    // The VC converts the already-committed space into a newline.
    var onFlickDown: (() -> Void)?
    private var touchStartY: CGFloat?
    private var flickFired = false

    /// V1.9 touch logger hook: every physical touch-down on any key is
    /// reported (with its window point) before any action fires — the
    /// raw material for measuring where Brian's thumb actually lands.
    static var onAnyTouchDown: ((KeyButton, CGPoint) -> Void)?

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        flickFired = false
        if let t = touches.first {
            touchStartY = t.location(in: nil).y
            KeyButton.onAnyTouchDown?(self, t.location(in: nil))
        }
        super.touchesBegan(touches, with: event)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesMoved(touches, with: event)
        // v0.9: during a trackpad session the finger's travel moves the
        // cursor — it must not flick an Enter.
        if KeyButton.trackpadMode { return }
        // v0.5 flick check: it must work on every space bar, including
        // the emoji page's.
        if isSpaceKey, !flickFired, let startY = touchStartY, let t = touches.first,
           t.location(in: nil).y - startY >= 24 {
            flickFired = true
            onFlickDown?()
        }
        // v0.59i: dragging across keys types NOTHING — slide-commit
        // and glide are gone; MyKeys is tap-only.
    }
}

class KeyboardViewController: UIInputViewController {

    private enum Mode { case letters, numbers, symbols, emoji }
    private enum Shift { case off, once, locked }

    private var mode: Mode = .letters
    // v0.70i (LABLOG entry #40): shift is re-derived from
    // the text before the cursor on every change
    // (recomputeShift) — the initial value is overwritten
    // before first paint, so the stale .once-on-reopen
    // arm is gone. The two manual latches record HIS
    // shift taps: manualOnce (he armed it; survives
    // backspaces until a letter is typed or the cursor
    // moves), manualOff (he disarmed at a sentence
    // start; holds while the sentence-start context
    // holds). Caps lock is never touched by recompute.
    private var shift: Shift = .off
    private var manualOnce = false
    private var manualOff = false

    private var mainStack: UIStackView!
    private var variantStrip: UIStackView!
    /// Second strip, only used by the log panel (v0.2 speed toggles).
    private var panelStrip: UIStackView!
    private var deleteTimer: Timer?
    private var heightConstraint: NSLayoutConstraint!
    private var lastShiftTap: Date?

    // Haptics — v0.2: ONLY the space bar has one (heavy double pulse).
    // Every other generator is gone (Brian: the pulse arrives after the
    // touch and the brain reads that delay as a slow keyboard).
    private let hapticHeavy = UIImpactFeedbackGenerator(style: .heavy)
    private let hapticMedium = UIImpactFeedbackGenerator(style: .medium)
    private let hapticLight = UIImpactFeedbackGenerator(style: .light)
    private var letterButtons: [KeyButton] = []
    private var shiftButton: KeyButton?
    /// The key whose character was just inserted on touch-down, so a
    /// long-press variant can replace it (delete + insert variant).
    private weak var pendingVariantKey: KeyButton?
    /// v0.4: the exact character the pending key inserted. variantTapped
    /// deletes ONLY if the document's last char still equals it — the
    /// defensive fix for the "á eats the previous letter" bug.
    private var pendingBaseChar: String? = nil
    /// v0.6: the variant strip's owner, captured in showVariants FROM
    /// THE BUTTON ITSELF, plus the exact document character it may
    /// replace (nil when the base char is verifiably NOT the document's
    /// last char). variantTapped trusts ONLY this — v0.5 forensics
    /// proved the touch-down pending state can point at the wrong key.
    private weak var variantOwner: KeyButton?
    private var variantExpected: String? = nil
    /// v0.59i: slide/glide typing is GONE (Brian's call, 2026-12-05)
    /// — the bk_slide_on_v1 / bk_slide_mode_v1 stores are never read
    /// again; a stale value on the phone is simply ignored.
    /// v0.8 (Brian): his words lived in ONE drawer shared between the
    /// app and the keyboard (App Groups). v0.16 (Brian): that drawer
    /// never existed under SideStore — the unsigned build drops the
    /// entitlement (verified 2026-11-14) — so EVERYTHING now lives in
    /// the keyboard's own drawer: wordStore IS .standard. The old
    /// suite is read once at first v0.16 launch to rescue his data
    /// (see rescueWordsFromDeadDrawer).
    static let appGroupID = "group.com.brianklauer.briankeys"
    lazy var wordStore: UserDefaults = .standard
    /// v0.9 (Brian): his switches live in the APP now (Opciones page)
    /// and travel through the same shared drawer as his words. The
    /// keyboard reads shared-first, local-second: a switch he flips in
    /// the app wins, and if the drawer does not survive SideStore his
    /// last in-keyboard values still apply.
    func settingBool(_ key: String, default def: Bool) -> Bool {
        if let v = wordStore.object(forKey: key) as? Bool { return v }
        if let v = UserDefaults.standard.object(forKey: key) as? Bool { return v }
        return def
    }
    private func refreshSettings() {
        prudentEnabled = settingBool(prudentKey, default: false)
        popupEnabled = settingBool(popupKey, default: true)
        suggEnabled = settingBool(suggKey, default: true)
        keyRowH = CGFloat(min(66, max(46, settingInt(keyHKey, default: 56))))
        keyGap = CGFloat(min(6, max(0, settingInt(keyGapKey, default: 0))))
        bordersOn = settingBool(bordersKey, default: true)
        enterKeyOn = settingBool(enterKeyKey, default: false)
        dismissMode = min(3, max(0, settingInt(dismissKey, default: 0)))
        keyFont = CGFloat(min(30, max(18, settingInt(fontKey, default: 22))))
        themeName = wordStore.string(forKey: themeKey)
            ?? UserDefaults.standard.string(forKey: themeKey) ?? "auto"
        spaceHaptic = min(2, max(0, settingInt(hapticKey, default: 2)))
        chipFont = CGFloat(min(24, max(13, settingInt(chipFontKey, default: 17))))
    }
    /// v0.6 (Brian): personal dictionary — words he pins himself
    /// (long-press a suggestion chip). They outrank learned words.
    private let personalKey = "bk_personal_v1"
    private lazy var personal: Set<String> = Set(wordStore.stringArray(forKey: personalKey) ?? [])
    /// v0.58i (diagnostics, spec §0): ONE source for the
    /// version — the log panel's flash, the My Words copy
    /// header and the diary headers all read these two
    /// constants; the port ritual sets them per build.
    private let appVersionShort = "v0.82i"
    private let versionMarker = "MyKeys v0.82i Colon"
    private var wordsPage = 0
    /// v0.6 (Brian): next-word prediction from HIS phrases — counts of
    /// (previous word → next word), learned when a word is completed.
    private let bigramKey = "bk_bigrams_v1"
    private lazy var bigrams: [String: [String: Int]] = {
        let raw = wordStore.dictionary(forKey: bigramKey) as? [String: [String: Int]] ?? [:]
        // v0.37i purge: pairs learned automatically under the old
        // rules go out with them — a pair survives only when BOTH
        // words are known (dictionary, seed, or saved by him).
        var out: [String: [String: Int]] = [:]
        for (prev, followers) in raw where isKnownWord(prev) {
            let kept = followers.filter { isKnownWord($0.key) }
            if !kept.isEmpty { out[prev] = kept }
        }
        return out
    }()
    private var lastCompletedWord: String? = nil
    /// v0.9 (Brian): ONE active language — the bilingual bar confused
    /// him the same way Apple's did ("over" offered before "ocurre").
    /// Spanish by default; he flips it in the 123 panel when he wants
    /// English. His own words (seeds, pinned, learned) always apply.
    private let langKey = "bk_lang_v1"
    private lazy var lang: String = wordStore.string(forKey: langKey)
        ?? UserDefaults.standard.string(forKey: langKey) ?? "es"
    /// v0.11 (Brian): the VISUAL EDITOR lives in the keyboard itself.
    /// The app-as-control-centre died with the shared drawer (the
    /// unsigned SideStore build drops the App Groups entitlement), so
    /// his switches, key size, gaps and borders are edited HERE, on the
    /// keyboard he is looking at, and saved in the keyboard's own store.
    private let keyHKey = "bk_key_h_v1"
    private let keyGapKey = "bk_key_gap_v1"
    private let bordersKey = "bk_borders_v1"
    private let enterKeyKey = "bk_enter_v1"   // v0.26: optional ⏎ key
    private var enterKeyOn = false
    /// v0.69i: the host field's return-key type, snapshotted
    /// for building the return key's face (refreshed in
    /// viewWillAppear and on every textDidChange).
    private var fieldReturnKeyType: UIReturnKeyType = .default
    private let returnKeyTag = 6901
    private let dismissKey = "bk_dismiss_v1"   // v0.32: 0 Flick, 1 Button, 2 Both, 3 Off
    private var dismissMode = 0
    private let fontKey = "bk_font_v1"
    private let themeKey = "bk_theme_v1"
    private let hapticKey = "bk_haptic_v1"
    private let chipFontKey = "bk_chipfont_v1"
    private var keyRowH: CGFloat = 56
    private var keyGap: CGFloat = 0
    private var bordersOn: Bool = true
    // v0.18 customization (Brian's picks): letter size, colour theme,
    // space-bar haptic strength.
    private var keyFont: CGFloat = 22
    private var themeName: String = "auto"   // auto | light | dark | contrast
    private var spaceHaptic: Int = 2         // 0 soft, 1 medium, 2 strong
    private var chipFont: CGFloat = 17       // v0.19: suggestion-chip text size
    private var editorOpen = false
    // Staged editor values: nothing persists until he taps Listo.
    private var edPrudent = false, edPopup = true, edSugg = true
    private var edH: CGFloat = 56, edGap: CGFloat = 0, edBorders = true
    private var edFont: CGFloat = 22, edTheme = "auto", edHaptic = 2
    private var edEnter = false   // v0.26: staged Enter-key option
    private var edDismiss = 0   // v0.32: staged Hide choice
    private var edLang = "es"   // v0.21: es | en | bi
    private var edChipFont: CGFloat = 17
    /// v0.12 (Brian): the big words editor — a full page like the
    /// visual editor, for his OWN words only (the old 5-per-page panel
    /// mixed ~750 learned words in and was useless for managing them).
    private var wordsOpen = false
    private var addingWord = false
    private var editorPreview: UIStackView?
    private var editorHLabel: UILabel?
    private var editorGapLabel: UILabel?
    private var editorFontLabel: UILabel?
    private var editorChipFontLabel: UILabel?
    /// Total keyboard height at the current key size/gaps, anchored on
    /// the known-good 315 at 56pt rows with zero gap.
    // v0.19: +34 — the suggestion bar is now TWO rows (78pt, was 44).
    private var kbBaseHeight: CGFloat { 373 + (keyRowH - 56) * 4 + keyGap * 3 }
    func settingInt(_ key: String, default def: Int) -> Int {
        if let v = wordStore.object(forKey: key) as? Int { return v }
        if let v = UserDefaults.standard.object(forKey: key) as? Int { return v }
        return def
    }
    /// All typing keys on the current page. Function keys are never
    /// in this list, which is what makes the proximity rescue safe
    /// (a rescued touch can only ever type a letter or space).
    private var typingKeys: [KeyButton] = []
    /// When the last single space was typed, for double-space → ". ".
    private var lastSpaceAt: Date?
    /// v0.58i (diagnostics, spec §2.5): the correction
    /// diary's session state. diarySessionID 0 = no session
    /// yet; the counter itself persists in bk_diarymeta_v1
    /// so ids never repeat across keyboard restarts.
    private var diarySessionID: Int = 0
    private var diaryLastAt: Date? = nil
    private var popupLabel: UILabel?

    /// v0.2 speed diet: the current word, tracked LOCALLY from our own
    /// inserts and deletes. Reading textDocumentProxy on every keystroke
    /// is a round-trip to the host app; the mirror takes it off the
    /// letter path. textDidChange resyncs it when a change comes from
    /// outside (field switch, cursor move, host-app edits).
    private var localWord: String = ""
    /// v0.30i: letters of the word AFTER the cursor, refreshed by
    /// updateSuggestions — non-empty only when Brian went back INTO
    /// a word to fix it.
    private var editSuffix: String = ""

    /// v0.51i (Corrector Lab Phase 5 — tap-a-word
    /// alternatives): the trigger state. tapCursorMoved is
    /// the T1 flag: set when a refresh is caused by a
    /// cursor move (selectionDidChange, or textDidChange
    /// resyncing to a word the mirror did not produce),
    /// cleared by every in-process key handler — the
    /// separator between "tapped an old word" and "just
    /// typed it". tapWord / tapFromSelection record the
    /// finished word the current bar was computed for, so
    /// chipTapped can run its tap-word branch from the
    /// captured state.
    private var tapCursorMoved = false
    private var tapWord: String? = nil
    private var tapFromSelection = false

    // MARK: - Suggestion bar (V1.7 — Phase 2, pulled forward by Brian)
    //
    // Completion only, never correction: up to 3 chips above the keys.
    // Sources, in priority order: (1) Brian's personal seed words,
    // (2) words the keyboard has LEARNED from his own typing (counted
    // when he completes them), (3) frequency-ordered ES and EN lists.
    // Matching ignores accents and case, so typing "alegr" offers
    // "alegría" — the accented form he skips at speed. Tapping a chip
    // replaces the current partial word and adds a space. Nothing is
    // ever inserted without his tap.

    private var suggestionBar: UIStackView!
    private var chips: [UIButton] = []
    private var currentSuggestions: [String] = []
    // v0.19: iOS's own spell checker, consulted for its guesses (see
    // computeSuggestions). Cached per word — it talks to the system
    // lexicon service, so we never ask twice for the same word.
    private let textChecker = UITextChecker()
    private var checkerCacheWord = ""
    private var checkerCache: [String] = []

    /// His own words — in no dictionary, top priority (design phase 3
    /// seeds; the in-app manager comes later).
    private let seedWords = ["chumaleeee", "wokiii", "tamos", "contat",
                             "cheverazo", "monasho", "Naná", "Rocío", "Leo",
                             "pelucha", "Pelusa", "kakachon"]
    private let learnedKey = "bk_learned_v1"
    private lazy var learned: [String: Int] = {
        let raw = wordStore.dictionary(forKey: learnedKey) as? [String: Int] ?? [:]
        // v0.37i purge (Brian): automatic learning is gone, and
        // what it had stored goes with it. A word no dictionary
        // knows may live ONLY in My Words, put there by his tap —
        // so this store keeps nothing but dictionary words (in
        // practice it empties: since v0.34i it held only the
        // auto-learned ones, Chichibu and friends included).
        return raw.filter { (w, _) in
            foldedESSet.contains(fold(w)) || foldedENSet.contains(fold(w))
        }
    }()
    /// Accent-folded forms of the learned words, cached (v0.2 diet).
    private var learnedFolded: [String: String] = [:]
    // (v0.34i's pending-graduation set died in v0.37i, with the
    // automatic learning it served.)

    // MARK: - Autocorrector (v0.33i — the standard rebuild)
    //
    // Brian's call (2026-11-24): suggestions and autocorrection are
    // NOT where MyKeys should be original — every market keyboard
    // does them well, so MyKeys takes the STANDARD model (AOSP's
    // cost list, ONE engine for chips and corrections, big
    // dictionaries, an undo chip after every fix) and spends its
    // originality on customisation instead. The old V1.8 "prudent"
    // judge — a separate engine with its own distance function and
    // a tiny candidate pool — was deleted whole; autoFix holds the
    // rules that replaced it. The switch (Editor -> Corrector) and
    // its pref key keep their V1.8 names so his setting survives.
    private let prudentKey = "bk_prudent_v1"
    private lazy var prudentEnabled: Bool = settingBool(prudentKey, default: false)
    // v0.33i: after the corrector changes a word, his original stays
    // on offer as the first chip (in quotes, like iOS) until he
    // starts the next word; reverting blacklists the word forever.
    private var pendingUndo: (original: String, corrected: String)?
    // v0.45i: a pair fix's original text can hold TWO words
    // ("pode os"), whose single fold() would never match
    // anything again — so a pair undo blacklists the folded
    // forms of the original words themselves, listed here.
    private var pendingUndoForms: [String]? = nil
    /// v0.72i (LABLOG entry #45): the opening-mark
    /// undo offer — set by a retro-insert, cleared
    /// by any letter or punctuation keystroke.
    /// suppressResync guards the cursor round trip
    /// so textDidChange/selectionDidChange ignore
    /// the synthetic move.
    /// v0.76i (LABLOG entry #49): the mark undo
    /// offer also carries pattern 8's retro-?/!
    /// tilde payload when the closing keystroke
    /// tilded a word — one tap then undoes mark
    /// and tilde together and blacklists both
    /// frames. mark == "" is a tilde-only offer
    /// (the ¿ was already in the sentence, or the
    /// mark gate declined); closing is the
    /// keystroke's mark, which markUndoVisible
    /// reads instead of deriving it from mark.
    private var pendingMarkUndo: (mark: String, placementClass: String, firstWordFold: String,
                                  tildes: [(original: String, corrected: String, frameKey: String, tokenIndex: Int)],
                                  split: (original: String, corrected: String, frameKey: String, tokenIndex: Int)?,
                                  closing: Character)?
    private var suppressResync = false
    private var markBlacklist: Set<String> =
        Set(UserDefaults.standard.stringArray(forKey: "bk_mark_blacklist_v1") ?? [])
    // v0.47i (pair memory): when the pending undo belongs
    // to a pair-memory fire, this holds the pair's
    // composite key (fold(typed) + \u{1} + fold(target)).
    // Undoing it erases and bans THAT pairing and never
    // touches noCorrect — he rejected the pairing, not
    // the word. It lives and dies exactly with
    // pendingUndo: every site that sets or clears one
    // sets or clears the other (nil except a memory fire).
    private var pendingPairKey: String? = nil
    // v0.71i (Corrector Lab Phase 9, LABLOG entry #41):
    // when the pending undo belongs to a PATTERN fire,
    // this holds the fire's frame key — the previous
    // word's fold + \u{1} + the typed fold, recorded at
    // fire time. Undoing it blacklists THAT FRAME in
    // patternBlacklist below and never touches
    // noCorrect: he rejected the swap in that frame,
    // not the word family (the S75 lesson — a fold-level
    // entry from a tildeFix undo silently gated the
    // whole pattern stage). It lives and dies exactly
    // with pendingUndo, like pendingPairKey.
    private var pendingPatternFrame: String? = nil
    /// v0.76i (LABLOG entry #49): pattern 8's
    /// forward fire stashes its frame key here so
    /// completeWord records it (not the generic
    /// prev+fold key) as the undo's blacklist
    /// entry — the retro branch keys its frames
    /// fold+prev+next-class, and both roads must
    /// honour the same undo.
    private var p8StashedFrameKey: String? = nil
    private let noCorrectKey = "bk_nocorrect_v1"
    private lazy var noCorrect: Set<String> = Set(wordStore.stringArray(forKey: noCorrectKey) ?? [])
    // v0.71i (LABLOG entry #41): the pattern stage's
    // own blacklist, keyed by frame (prev fold + \u{1} +
    // typed fold). The pattern stage runs regardless of
    // the fold-level noCorrect — agreement and accent
    // are different judges — and a fire is blocked iff
    // its frame stands here. Only pattern-fire undos
    // populate it; TF/ED keep their fold gate.
    private let patternBlacklistKey = "bk_pattern_blacklist_v1"
    private lazy var patternBlacklist: Set<String> = Set(wordStore.stringArray(forKey: patternBlacklistKey) ?? [])
    // v0.47i (pair memory): three small stores in the
    // same drawer as My Words and noCorrect — the pairs
    // he has taught by tapping (folded typed form ->
    // canonical chosen surface -> count), each pair's
    // last-tap time (composite key -> epoch seconds,
    // for tie-breaks and eviction), and the pairings an
    // undo has killed. Every mutation writes immediately,
    // like personal/noCorrect: a count he just earned
    // must not be losable inside the 5-second flush pipe.
    private let pairCountsKey = "bk_paircounts_v1"
    private lazy var pairCounts: [String: [String: Int]] =
        wordStore.dictionary(forKey: pairCountsKey) as? [String: [String: Int]] ?? [:]
    private let pairSeenKey = "bk_pairseen_v1"
    private lazy var pairSeen: [String: Double] =
        wordStore.dictionary(forKey: pairSeenKey) as? [String: Double] ?? [:]
    private let pairBanKey = "bk_pairban_v1"
    private lazy var pairBan: [String] = wordStore.stringArray(forKey: pairBanKey) ?? []
    private var undoOffer: (original: String, corrected: String)? {
        guard let u = pendingUndo, localWord.isEmpty, editSuffix.isEmpty,
              (textDocumentProxy.documentContextBeforeInput ?? "").hasSuffix(u.corrected + " ")
        else { return nil }
        return u
    }
    private lazy var foldedESSet: Set<String> = Set(foldedES)
    private lazy var foldedENSet: Set<String> = Set(foldedEN)
    /// v0.74i (Corrector Lab entry #47, M2-6000):
    /// the strict prefixes (length >= 3) of every
    /// list fold ranked < 6000 in either list —
    /// the index the ED prefix stand-down reads.
    /// The lab's index keeps the best rank per
    /// prefix, but its guard only asks whether a
    /// completion exists, so existence is all this
    /// set carries. Both lists always (the lab
    /// builds from both fold lists regardless of
    /// the language mode).
    private lazy var prefixCompletions6k: Set<String> = {
        var s = Set<String>()
        for list in [foldedES, foldedEN] {
            for cf in list.prefix(6000) where cf.count > 3 {
                for i in 3..<cf.count {
                    s.insert(String(cf.prefix(i)))
                }
            }
        }
        return s
    }()
    private lazy var foldedES: [String] = WordLists.es.map { fold($0) }
    private lazy var foldedEN: [String] = WordLists.en.map { fold($0) }
    private lazy var foldedSeeds: [String] = seedWords.map { fold($0) }

    private func fold(_ s: String) -> String {
        s.lowercased().folding(options: .diacriticInsensitive, locale: nil)
    }

    /// v0.16 (Brian): the shared drawer is dead (see wordStore). On
    /// the first v0.16 launch, rescue EVERYTHING the keyboard kept in
    /// the old suite — his words, counts, language, switches, geometry
    /// and emoji tallies — into the keyboard's own drawer. A key is
    /// copied only when the local drawer does not have it yet, so the
    /// rescue can never overwrite anything newer.
    private func rescueWordsFromDeadDrawer() {
        let local = UserDefaults.standard
        guard local.object(forKey: "bk_local_home_v16") == nil,
              let dead = UserDefaults(suiteName: KeyboardViewController.appGroupID)
        else { return }
        let keys = [personalKey, learnedKey, bigramKey, langKey,
                    prudentKey, popupKey, suggKey,
                    keyHKey, keyGapKey, bordersKey, logOnKey,
                    "bk_emoji_counts_v1", "bk_emoji_recents_v1"]
        for k in keys {
            if local.object(forKey: k) == nil, let v = dead.object(forKey: k) {
                local.set(v, forKey: k)
            }
        }
        local.set(true, forKey: "bk_local_home_v16")
    }

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        rescueWordsFromDeadDrawer()   // v0.16: before anything reads his words
        refreshSettings()   // v0.9: his switches, as last set in the app
        hapticHeavy.prepare()
        // Seed the folded-form cache for learned words (v0.2 diet:
        // computeSuggestions used to re-fold every learned word on
        // every single keystroke).
        learnedFolded = Dictionary(uniqueKeysWithValues: learned.keys.map { ($0, fold($0)) })

        // V1.9 touch logger: observe every key's physical touch-down.
        KeyButton.onAnyTouchDown = { [weak self] key, wpt in
            self?.touchDownObserved(key, windowPoint: wpt)
        }

        heightConstraint = NSLayoutConstraint(item: view!, attribute: .height,
                                        relatedBy: .equal, toItem: nil,
                                        attribute: .notAnAttribute,
                                        multiplier: 1.0, constant: kbBaseHeight)
        heightConstraint.priority = UILayoutPriority(999)
        view.addConstraint(heightConstraint)

        mainStack = UIStackView()
        mainStack.axis = .vertical
        mainStack.distribution = .fill
        mainStack.spacing = 0   // v0.4: ZERO gaps between key rows (Brian's idea)
        // The tray shows through the rounded corners of the touching keys.
        applyTrayColor()
        mainStack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(mainStack)
        NSLayoutConstraint.activate([
            mainStack.topAnchor.constraint(equalTo: view.topAnchor, constant: 6),
            mainStack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -6),
            mainStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 4),
            mainStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -4)
        ])

        // The suggestion bar is a persistent view, re-added on every
        // rebuild (clearStack wipes the stack's arranged subviews).
        suggestionBar = UIStackView()
        // v0.19 (Brian): TWO thinner rows of chips instead of one —
        // 6 suggestions instead of 3, so pairs like grabo/grabó fit.
        // v0.34i (Brian): THREE rows of 30pt — 9 chips, so the
        // relevant options stop being cut for lack of room.
        suggestionBar.axis = .vertical
        suggestionBar.distribution = .fill
        suggestionBar.spacing = 6
        suggestionBar.heightAnchor.constraint(equalToConstant: 102).isActive = true
        let chipRows: [UIStackView] = (0..<3).map { _ in
            let r = UIStackView()
            r.axis = .horizontal
            r.distribution = .fillEqually
            r.spacing = 6
            r.heightAnchor.constraint(equalToConstant: 30).isActive = true
            suggestionBar.addArrangedSubview(r)
            return r
        }
        chips = (0..<9).map { i in
            let c = UIButton(type: .system)
            c.titleLabel?.font = .systemFont(ofSize: chipFont, weight: .medium)
            c.setTitleColor(keyTitleColor, for: .normal)
            c.backgroundColor = keyColor
            c.layer.cornerRadius = 8
            c.tag = i
            c.addTarget(self, action: #selector(chipTapped(_:)), for: .touchUpInside)
            // v0.6: long-press a chip = pin that word as HIS (personal
            // dictionary, top priority in future suggestions).
            let chipLP = UILongPressGestureRecognizer(target: self, action: #selector(chipLongPressed(_:)))
            chipLP.minimumPressDuration = 0.45
            c.addGestureRecognizer(chipLP)
            chipRows[i / 3].addArrangedSubview(c)
            return c
        }

        buildKeyboard()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refreshSettings()   // v0.9: pick up switches he flipped in the app
        applyAppAppearance()   // v0.17: match the app's requested look
        applyTrayColor()   // v0.18: themeName is fresh from refreshSettings now
        // v0.18: cached pages keep the colours of whenever they were
        // built. If the light/dark flip happened while the keyboard was
        // closed, traitCollectionDidChange never fires and a cached page
        // (Brian saw the numbers page stay WHITE in a dark app) keeps the
        // old look. Rebuilding once per open keeps pages consistent;
        // the cache still serves switches within the session.
        pageCache.removeAll()
        suppressNextCacheSave = true   // v0.22: detachAll would re-save it
        // v0.19: the LETTERS page is baked once in viewDidLoad — before
        // applyAppAppearance ever reads the app's declared look — and no
        // path repainted it afterwards, so it kept the phone's style
        // while pages built later (numbers) followed the app. That is
        // Brian's "dark in letters, light in numbers" in BOTH v0.17 and
        // v0.18. Repaint the visible page now that the look is settled.
        // v0.30i (Brian, 2026-11-23): swipe DOWN to put the keyboard
        // away — he sometimes opens it by tapping a text box by
        // accident and it eats half the screen. The pan must START
        // above the bottom row (space lives there: flick = Enter,
        // long-press = trackpad) and travel mostly straight down.
        // cancelsTouchesInView = false, so typing is never
        // stolen. The hide itself is
        // UIInputViewController.dismissKeyboard() — the first
        // v0.30i build FAILED because UIApplication.shared is
        // NS_EXTENSION_UNAVAILABLE inside extensions.
        let dismissPan = UIPanGestureRecognizer(target: self, action: #selector(dismissPanMoved(_:)))
        dismissPan.cancelsTouchesInView = false
        view.addGestureRecognizer(dismissPan)
        // v0.69i: read the field's return-key type BEFORE the
        // pages build, so the return key is born wearing the
        // right face (the cache was just emptied above).
        fieldReturnKeyType = textDocumentProxy.returnKeyType ?? .default
        // v0.70i (LABLOG entry #40): a reopen is a
        // cursor-move-class trigger — the manual latches
        // clear and shift re-derives from the text before
        // the pages build (the stale .once on reopen
        // mid-sentence is gone).
        recomputeShift(cursorMove: true)
        // buildKeyboardNow, NOT buildKeyboard: the snapshot cover is
        // pointless (and possibly a blank flash) before first layout.
        buildKeyboardNow()
    }

    /// v0.17 (Brian): first the app, then iOS — like Apple's keyboard.
    /// The app declares the appearance it wants on its text field and
    /// the proxy carries it here; a third-party keyboard has to READ
    /// it and re-skin itself (MyKeys never did, so it fell back to the
    /// phone's own mode and clashed with light-locked apps). When the
    /// app declares nothing (.default), follow the phone as before.
    /// Changing the override fires traitCollectionDidChange, which
    /// already rebuilds with fresh colours.
    /// v0.20 HYPOTHESIS (Brian verifies): the style applyAppAppearance
    /// decided on, kept so solidImage can bake the key colours with
    /// THIS style explicitly. The ambient traitCollection still lags
    /// one beat behind the override when viewWillAppear rebuilds —
    /// v0.19's miss: dynamic chips rendered light while the baked
    /// keys stayed dark, in the same screenshot.
    private var effectiveStyle: UIUserInterfaceStyle = .unspecified

    private func applyAppAppearance() {
        let want: UIUserInterfaceStyle
        // v0.18: a theme Brian picked himself beats the app's request.
        switch themeName {
        case "light": want = .light
        case "dark", "contrast": want = .dark
        default:
            switch textDocumentProxy.keyboardAppearance {
            case .dark: want = .dark
            case .light: want = .light
            default: want = .unspecified
            }
        }
        effectiveStyle = want
        if overrideUserInterfaceStyle != want {
            overrideUserInterfaceStyle = want
        }
    }

    /// v0.18: the tray behind the keys — black on the contrast theme,
    /// the usual iPhone tray grey otherwise.
    private func applyTrayColor() {
        if themeName == "contrast" {
            view.backgroundColor = .black
        } else {
            view.backgroundColor = UIColor { traits in
                traits.userInterfaceStyle == .dark
                    ? UIColor(red: 0.17, green: 0.17, blue: 0.18, alpha: 1)
                    : UIColor(red: 0.82, green: 0.83, blue: 0.86, alpha: 1)
            }
        }
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        // v0.72i (LABLOG entry #45): a retro-insert's
        // cursor round trip is synthetic — the mark
        // stage re-derives localWord and shift from
        // the document itself when it lands.
        if suppressResync { return }
        applyAppAppearance()   // v0.17: the field (and its look) can change under us
        refreshReturnKey()   // v0.69i: the return key wears the field's face
        // If the proxy's word disagrees with our mirror, the change came
        // from outside: adopt it and refresh the bar. When they agree,
        // our own action handler already updated it — this is what keeps
        // suggestions at ONE compute per keystroke (v0.2 diet).
        let proxyWord = currentWord()
        let moved = proxyWord != localWord
        // v0.70i (LABLOG entry #40): shift re-derives from
        // the text on every change; a resync is a
        // cursor-move-class event and clears the manual
        // latches first (our own handlers keep the mirror
        // in sync synchronously, so our edits never read
        // as moves — a manual arm survives our backspaces).
        recomputeShift(cursorMove: moved)
        if moved {
            // v0.51i: a resync to a word the mirror did not
            // produce is a cursor-move-class event — it sets
            // the tap-word trigger's T1 flag (design §1).
            tapCursorMoved = true
            localWord = proxyWord
            updateSuggestions()
        }
    }

    /// v0.19 (Brian): he taps back into an earlier word to fix it and
    /// the bar showed nothing for it — cursor MOVES fire this callback,
    /// not textDidChange, and we never implemented it. Adopt the word
    /// under the cursor exactly like an outside text change.
    override func selectionDidChange(_ textInput: UITextInput?) {
        super.selectionDidChange(textInput)
        // v0.72i (LABLOG entry #45): the synthetic
        // round trip must not arm the tap-word
        // trigger either.
        if suppressResync { return }
        // v0.51i: a cursor move sets the tap-word trigger's
        // T1 flag; every in-process key handler clears it.
        tapCursorMoved = true
        // v0.51i (Corrector Lab Phase 5, design hole 1):
        // when his tap SELECTS the word, the word lives in
        // selectedText — a property this keyboard has never
        // read. The context before the input then ends
        // before the selection, so currentWord() answers
        // for the previous word's tail and the bar looked
        // empty. A single letter-run selection is the
        // strongest tap signal there is: refresh for it
        // directly, whatever the mirror says.
        if let sel = textDocumentProxy.selectedText, tapIsLetterRun(sel) {
            // v0.70i (LABLOG entry #40): a selection is a
            // cursor move — the manual shift latches clear
            // and the display re-derives.
            recomputeShift(cursorMove: true)
            updateSuggestions()
            return
        }
        let proxyWord = currentWord()
        // v0.70i: same cursor-move reading as textDidChange
        // — a resync clears the latches; our own edits'
        // echoes just re-derive.
        recomputeShift(cursorMove: proxyWord != localWord)
        if proxyWord != localWord {
            localWord = proxyWord
            updateSuggestions()
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        flushLog()   // v0.2: don't strand buffered log events
        flushStores()   // v0.26: don't strand un-persisted learning
        flushDiaryNow()   // v0.79i: the diary's throttled write lands too
        storeQueue.sync {}   // v0.79i: drain queued writes before suspension
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // v0.2: cache the typing keys' frames at layout time instead
        // of converting ~30 frames on every rescue lookup.
        for key in typingKeys where key.window != nil {
            KeyButton.frameCache[ObjectIdentifier(key)] = key.convert(key.bounds, to: nil)
        }
    }

    // MARK: - Keyboard construction

    private func clearStack() {
        for arranged in mainStack.arrangedSubviews {
            mainStack.removeArrangedSubview(arranged)
            arranged.removeFromSuperview()
        }
    }

    /// v0.13 queued (Brian, 2026-11-14): page changes must be INSTANT.
    /// His report: switching letters/capitals/numbers flashed the whole
    /// keyboard white for a moment — visually confusing, felt like the
    /// keys were blank. There is NO explicit animation in this code
    /// (verified: no UIView.animate anywhere); the working hypothesis
    /// is that the rebuild tears the whole stack down and rebuilds it,
    /// and a frame of empty tray shows through between the two. The
    /// cure below runs the entire swap with actions disabled and forces
    /// layout inside the same transaction, so the new page lands in a
    /// single frame with nothing in between.
    private func buildKeyboard() {
        // v0.14 flash attempt #2 (HYPOTHESIS — v0.13's transaction did
        // not kill the flash): cover the swap with a snapshot of the
        // page as it is now; the rebuilt page is only revealed on the
        // next frame, complete, so no intermediate state can show.
        let cover = view.snapshotView(afterScreenUpdates: false)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        UIView.performWithoutAnimation {
            buildKeyboardNow()
            view.layoutIfNeeded()
        }
        CATransaction.commit()
        if let cover = cover {
            cover.frame = view.bounds
            view.addSubview(cover)
            DispatchQueue.main.async { cover.removeFromSuperview() }
        }
    }

    // v0.15 flash attempt #3 (HYPOTHESIS): PERSISTENT PAGES. Each mode
    // page is built once; switching detaches its views into a cache
    // and reattaches them later — no rebuild, like Apple's keyboard.
    // Attempts #1 (no-animation transaction) and #2 (snapshot cover)
    // both failed. The editor pages are never cached (stateful, rare).
    private struct CachedPage {
        var views: [UIView]
        var typingKeys: [KeyButton]
        var letterButtons: [KeyButton]
        var shiftButton: KeyButton?
        var height: CGFloat
    }
    private var pageCache: [Mode: CachedPage] = [:]
    // v0.22: when a rebuild is meant to DROP the cached pages
    // (appearance flip, editor applied), detachAll must not save
    // the visible page straight back into the cache — that silent
    // re-save is why the letters page kept its viewDidLoad colours
    // through v0.19's repaint and v0.20's effectiveStyle bake:
    // the repaint never happened, the dark page was reattached.
    private var suppressNextCacheSave = false
    private var shownModePage: Mode? = nil
    private var emojiStale = false

    /// Empties the stack. If a mode page was showing, its content views
    /// go into the cache ALIVE instead of being destroyed.
    private func detachAll() {
        let arranged = mainStack.arrangedSubviews
        guard !arranged.isEmpty else { return }
        var prefix = (arranged.first === suggestionBar) ? 1 : 0
        prefix += 2   // the variant strip and the panel strip follow
        if arranged.count > prefix, let m = shownModePage, !suppressNextCacheSave {
            let content = Array(arranged[prefix...])
            pageCache[m] = CachedPage(views: content,
                                      typingKeys: typingKeys,
                                      letterButtons: letterButtons,
                                      shiftButton: shiftButton,
                                      height: heightConstraint.constant)
            for v in content {
                mainStack.removeArrangedSubview(v)
                v.removeFromSuperview()
            }
        }
        for v in mainStack.arrangedSubviews {
            mainStack.removeArrangedSubview(v)
            v.removeFromSuperview()
        }
        shownModePage = nil
        suppressNextCacheSave = false   // v0.22: one-shot
    }

    private func buildKeyboardNow() {
        detachAll()
        typingKeys = []
        pendingVariantKey = nil
        pendingBaseChar = nil
        // v0.4 (Brian): coming back to the letters after "? ", "! " or
        // ". " must start capitalised. The keys built below read
        // `shift` for their titles, so re-deriving here covers the
        // ABC-return path that spaceTapped's own recompute missed
        // (mode was still .symbols then). v0.70i: recomputeShift
        // derives both ways — returning to letters mid-word now
        // also DISARMS a stale capital (LABLOG entry #40).
        recomputeShift()

        mainStack.spacing = keyGap
        // v0.14 (Brian): on the emoji page the suggestion bar is
        // useless — its space goes to the two category rows instead.
        if mode != .emoji { mainStack.addArrangedSubview(suggestionBar) }

        // Variants strip (hidden until a long-press).
        variantStrip = UIStackView()
        variantStrip.axis = .horizontal
        variantStrip.distribution = .fillEqually
        variantStrip.spacing = 5
        variantStrip.isHidden = true
        variantStrip.heightAnchor.constraint(equalToConstant: 40).isActive = true
        mainStack.addArrangedSubview(variantStrip)

        // Second strip (hidden unless the log panel is open, v0.2).
        panelStrip = UIStackView()
        panelStrip.axis = .horizontal
        panelStrip.distribution = .fillEqually
        panelStrip.spacing = 5
        panelStrip.isHidden = true
        panelStrip.heightAnchor.constraint(equalToConstant: 40).isActive = true
        mainStack.addArrangedSubview(panelStrip)

        // v0.11/v0.12: the editor pages replace the key rows.
        if wordsOpen {
            buildWordsEditor()
        } else if editorOpen {
            buildEditor()
        } else if let cached = pageCache[mode], !(mode == .emoji && emojiStale) {
            // v0.15: reattach the cached page — no rebuild at all.
            typingKeys = cached.typingKeys
            letterButtons = cached.letterButtons
            shiftButton = cached.shiftButton
            for v in cached.views { mainStack.addArrangedSubview(v) }
            heightConstraint.constant = cached.height
            shownModePage = mode
            if mode == .letters { applyShiftVisuals() }
        } else {
            if mode != .emoji { heightConstraint.constant = kbBaseHeight }
            switch mode {
            case .letters: buildLetters()
            case .numbers: buildNumbers()
            case .symbols: buildSymbols()
            case .emoji: buildEmoji(); emojiStale = false
            }
            shownModePage = mode
        }
        updateSuggestions()
    }

    // v0.3: iPhone-style palette (Brian asked for Apple's look): white
    // keycaps in light mode, mid-grey in dark mode, grey function keys.
    /// v0.18: on the contrast theme the keys are white/yellow, so their
    /// text stays black even though the traits run dark.
    private var keyTitleColor: UIColor { themeName == "contrast" ? .black : .label }
    private var keyColor: UIColor {
        if themeName == "contrast" { return UIColor(red: 1, green: 1, blue: 1, alpha: 1) }
        return UIColor { t in t.userInterfaceStyle == .dark
            ? UIColor(red: 0.36, green: 0.36, blue: 0.38, alpha: 1)
            : UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1) }
    }
    private var functionKeyColor: UIColor {
        if themeName == "contrast" { return UIColor(red: 1.0, green: 0.84, blue: 0.10, alpha: 1) }
        return UIColor { t in t.userInterfaceStyle == .dark
            ? UIColor(red: 0.20, green: 0.20, blue: 0.22, alpha: 1)
            : UIColor(red: 0.66, green: 0.68, blue: 0.72, alpha: 1) }
    }
    // Pressed-state colours: keys visibly react the instant they are
    // touched — part of "responde lento" was that nothing SEEMED to happen.
    private var keyPressedColor: UIColor {
        if themeName == "contrast" { return UIColor(white: 0.80, alpha: 1) }
        return UIColor { t in t.userInterfaceStyle == .dark
            ? UIColor(red: 0.52, green: 0.52, blue: 0.55, alpha: 1)
            : UIColor(red: 0.84, green: 0.85, blue: 0.87, alpha: 1) }
    }
    private var functionPressedColor: UIColor {
        if themeName == "contrast" { return UIColor(red: 0.85, green: 0.68, blue: 0.05, alpha: 1) }
        return UIColor { t in t.userInterfaceStyle == .dark
            ? UIColor(red: 0.30, green: 0.30, blue: 0.32, alpha: 1)
            : UIColor(red: 0.52, green: 0.54, blue: 0.58, alpha: 1) }
    }

    private func solidImage(_ color: UIColor) -> UIImage {
        // v0.3: bake the 1x1 image with the KEYBOARD's own trait
        // collection. The default renderer uses the main screen's traits;
        // when the host app asks the keyboard for the other appearance,
        // the frozen image kept the wrong mode's colour while the labels
        // followed the view — Brian's "se invierte el color" (2026-11-12).
        // v0.20: resolve against the EFFECTIVE style when one is set,
        // so a bake that happens before the override lands on the
        // trait collection still freezes the intended colour.
        let traits = effectiveStyle == .unspecified
            ? traitCollection
            : UITraitCollection(traitsFrom: [traitCollection,
                UITraitCollection(userInterfaceStyle: effectiveStyle)])
        let resolved = color.resolvedColor(with: traits)
        return UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1)).image { ctx in
            resolved.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
        }
    }

    // v0.3: if the appearance flips while the keyboard is up, repaint
    // everything in the new mode instead of keeping frozen images.
    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.userInterfaceStyle != traitCollection.userInterfaceStyle,
           mainStack != nil {
            pageCache.removeAll()   // v0.15: cached pages hold old colours
            suppressNextCacheSave = true   // v0.22: don't re-save the stale page
            buildKeyboard()
        }
    }

    /// Paint a key with 1x1 colour images so the .highlighted state can
    /// differ — a plain backgroundColor cannot express "pressed".
    private func paint(_ b: KeyButton, normal: UIColor, pressed: UIColor) {
        b.setBackgroundImage(solidImage(normal), for: .normal)
        b.setBackgroundImage(solidImage(pressed), for: .highlighted)
        b.backgroundColor = nil
        b.layer.masksToBounds = true
    }

    private func makeRow(_ keys: [KeyButton], equal: Bool = true) -> UIStackView {
        let row = UIStackView()
        row.axis = .horizontal
        // .fillEqually for uniform key rows: with plain .fill the stack gives
        // ALL spare width to the first key (V1.1 bug: giant Q and A keys).
        row.distribution = equal ? .fillEqually : .fill
        row.spacing = keyGap   // v0.4: keys touch — no dead gap to fall into
        row.heightAnchor.constraint(equalToConstant: keyRowH).isActive = true
        for key in keys { row.addArrangedSubview(key) }
        return row
    }

    private func letterKey(_ char: String, variants: [String] = []) -> KeyButton {
        let display = (shift == .off) ? char : char.uppercased()
        let b = KeyButton(type: .system)
        b.setTitle(display, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: keyFont, weight: .medium)
        b.setTitleColor(keyTitleColor, for: .normal)
        paint(b, normal: keyColor, pressed: keyPressedColor)
        b.layer.cornerRadius = 12
        outline(b)
        b.variants = variants
        b.haptic = .lightKey
        b.accessibilityLabel = char
        // Letters register on touch DOWN, not touch-up (V1.5): at Brian's
        // speed the thumb lands, slides a hair, and lifts outside the key,
        // so touchUpInside never fired. Fast keyboards commit on contact.
        b.addTarget(self, action: #selector(letterTouchedDown(_:)), for: .touchDown)
        b.addTarget(self, action: #selector(keyTouchedDown(_:)), for: .touchDown)
        typingKeys.append(b)
        if !variants.isEmpty { addLongPress(to: b) }
        return b
    }

    private func functionKey(_ title: String, action: Selector, flex: CGFloat = 1.0) -> KeyButton {
        let b = KeyButton(type: .system)
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 18, weight: .medium)
        b.setTitleColor(keyTitleColor, for: .normal)
        paint(b, normal: functionKeyColor, pressed: functionPressedColor)
        b.layer.cornerRadius = 12
        outline(b)
        b.haptic = .select
        b.addTarget(self, action: action, for: .touchUpInside)
        b.addTarget(self, action: #selector(keyTouchedDown(_:)), for: .touchDown)
        b.setContentHuggingPriority(.defaultLow, for: .horizontal)
        // V1.9: long-press on a page key (123 / ABC / #+=) opens the
        // touch-log panel — recording toggle, copy, erase.
        if ["123", "ABC", "#+="].contains(title) {
            let lp = UILongPressGestureRecognizer(target: self, action: #selector(logPanelPressed(_:)))
            lp.minimumPressDuration = 0.4
            b.addGestureRecognizer(lp)
        }
        return b
    }

    /// v0.69i (Brian): the delete key's \u{232B} text glyph
    /// read minuscule — functionKey draws titles at 18 pt
    /// while his letters run at 30, and U+232B's ink is
    /// small inside its em box on top of that. The v0.42i
    /// hide-button cure, applied to every page's delete
    /// key: the SF Symbol delete.left as the image, title
    /// nil. The tap log keeps naming it \u{232B} (keyLabel
    /// reads the accessibility label first), and if the
    /// symbol is ever missing the glyph stays, enlarged.
    private func deleteKey() -> KeyButton {
        let del = functionKey("\u{232B}", action: #selector(deleteTapped))
        if let sym = UIImage(systemName: "delete.left",
                             withConfiguration: UIImage.SymbolConfiguration(pointSize: 25, weight: .medium)) {
            del.setTitle(nil, for: .normal)
            del.setImage(sym, for: .normal)
            del.tintColor = keyTitleColor
            del.accessibilityLabel = "\u{232B}"
        } else {
            del.titleLabel?.font = .systemFont(ofSize: 26)
        }
        return del
    }

    @objc private func keyTouchedDown(_ sender: KeyButton) {
        // v0.2: haptics ONLY on the space bar — a heavy double pulse.
        // All other keys are silent: at Brian's speed the pulse lands
        // after the letter and reads as lag, not as feel.
        guard sender.haptic == .heavySpace else { return }
        // v0.18: Brian picks the strength in the editor (Haptic pill).
        switch spaceHaptic {
        case 0:
            hapticLight.impactOccurred(intensity: 0.8)
            hapticLight.prepare()
        case 1:
            hapticMedium.impactOccurred(intensity: 0.9)
            hapticMedium.prepare()
        default:
            hapticHeavy.impactOccurred(intensity: 0.85)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.07) { [weak self] in
                self?.hapticHeavy.impactOccurred(intensity: 0.55)
                self?.hapticHeavy.prepare()
            }
            hapticHeavy.prepare()
        }
    }

    private func addLongPress(to button: KeyButton) {
        let lp = UILongPressGestureRecognizer(target: self, action: #selector(longPressed(_:)))
        lp.minimumPressDuration = 0.35
        button.addGestureRecognizer(lp)
    }

    // MARK: Letters page

    private func buildLetters() {
        letterButtons = []
        let digits = ["1","2","3","4","5","6","7","8","9","0"]
        let row1Letters = ["q","w","e","r","t","y","u","i","o","p"]
        var row1: [KeyButton] = []
        for (i, ch) in row1Letters.enumerated() {
            var v = [digits[i]]
            switch ch {
            case "e": v.append("é")
            case "u": v.append(contentsOf: ["ú", "ü"])
            case "i": v.append("í")
            case "o": v.append("ó")
            default: break
            }
            let k = letterKey(ch, variants: v)
            row1.append(k); letterButtons.append(k)
        }
        mainStack.addArrangedSubview(makeRow(row1))

        var row2: [KeyButton] = []
        for ch in ["a","s","d","f","g","h","j","k","l"] {
            var v: [String] = []
            if ch == "a" { v = ["á"] }
            let k = letterKey(ch, variants: v)
            // L was dropped in 4 of 7 V1.4 test texts — it sits at the row's
            // right edge where Brian's wide thumb makes partial contact.
            // Give it a bigger invisible net (steals a slice from K's edge).
            // (The V1.7 proximity rescue also assigns it the screen edge.)
            // v0.4: no hitExpand anywhere — with zero gaps the frames tile
            // exactly; an expansion would steal from the neighbour.
            row2.append(k); letterButtons.append(k)
        }
        mainStack.addArrangedSubview(makeRow(row2))

        // Row 3: SHIFT | z x c v b n m | DELETE — every cell the same size
        // (Brian's call, V1.5): a uniform grid, BlackBerry-style.
        let shiftBtn = functionKey(shift == .off ? "⇧" : "⇪", action: #selector(shiftTapped(_:)))
        shiftBtn.isShiftKey = true
        if shift != .off { paint(shiftBtn, normal: .systemOrange, pressed: .systemOrange) }
        shiftButton = shiftBtn
        var row3: [KeyButton] = [shiftBtn]
        for ch in ["z","x","c","v","b","n","m"] {
            // Brian's call: no Ñ key — Ñ lives on long-press N instead.
            let k = letterKey(ch, variants: ch == "n" ? ["ñ"] : [])
            row3.append(k); letterButtons.append(k)
        }
        let del = deleteKey()
        del.isDeleteKey = true
        del.haptic = .rigidDelete
        addDeleteHold(to: del)
        row3.append(del)
        mainStack.addArrangedSubview(makeRow(row3))

        mainStack.addArrangedSubview(bottomRow(modeTitle: "123", modeAction: #selector(showNumbers)))
    }

    // MARK: Numbers page

    private func buildNumbers() {
        mainStack.addArrangedSubview(makeRow("1234567890".map { letterKey(String($0)) }))
        // v0.29i (Brian, 2026-11-20): the yen sign sits next to the
        // dollar on the numbers page too (it also stays on the
        // symbols page, where it already lived).
        mainStack.addArrangedSubview(makeRow(["-", "/", ":", ";", "(", ")", "$", "¥", "&", "@", "\""].map { punctKey($0) }))
        var row3: [KeyButton] = [functionKey("#+=", action: #selector(showSymbols))]
        for ch in [".", ",", "?", "!", "'"] { row3.append(punctKey(ch)) }
        let del = deleteKey()
        del.isDeleteKey = true
        del.haptic = .rigidDelete
        addDeleteHold(to: del)
        row3.append(del)
        mainStack.addArrangedSubview(makeRow(row3))
        mainStack.addArrangedSubview(bottomRow(modeTitle: "ABC", modeAction: #selector(showLetters)))
    }

    // MARK: Symbols page

    private func buildSymbols() {
        mainStack.addArrangedSubview(makeRow(["[", "]", "{", "}", "#", "%", "^", "*", "+", "="].map { punctKey($0) }))
        mainStack.addArrangedSubview(makeRow(["_", "\\", "|", "~", "<", ">", "€", "£", "¥", "•"].map { punctKey($0) }))
        var row3: [KeyButton] = [functionKey("123", action: #selector(showNumbers))]
        for ch in [".", ",", "?", "!", "'"] { row3.append(punctKey(ch)) }
        let del = deleteKey()
        del.isDeleteKey = true
        del.haptic = .rigidDelete
        addDeleteHold(to: del)
        row3.append(del)
        mainStack.addArrangedSubview(makeRow(row3))
        mainStack.addArrangedSubview(bottomRow(modeTitle: "ABC", modeAction: #selector(showLetters)))
    }

    private func punctKey(_ char: String) -> KeyButton {
        letterKey(char)   // letterKey already paints it as a typing key
    }

    // MARK: Bottom row (shared)

    // v0.5 (Brian): our own emoji page — his pick over jumping to the
    // system emoji keyboard. ☺ on the letters page opens it; tapping an
    // emoji inserts it and the page STAYS open (several in a row is
    // normal); ABC comes back to the letters.
    private var emojiPage = 0
    // v0.14: sections — 0 = ⭐ Top (most used, then recent), 1...9 =
    // EmojiData.categories. Usage is tracked locally per emoji tap.
    private var emojiSection = 0
    private var emojiCounts: [String: Int] = [:]
    private var emojiRecents: [String] = []
    private var emojiUseLoaded = false

    private func ensureEmojiUse() {
        if emojiUseLoaded { return }
        emojiUseLoaded = true
        emojiCounts = wordStore.dictionary(forKey: "bk_emoji_counts_v1") as? [String: Int] ?? [:]
        emojiRecents = wordStore.array(forKey: "bk_emoji_recents_v1") as? [String] ?? []
    }

    private func recordEmojiUse(_ e: String) {
        ensureEmojiUse()
        emojiCounts[e, default: 0] += 1
        emojiRecents.removeAll { $0 == e }
        emojiRecents.insert(e, at: 0)
        if emojiRecents.count > 96 { emojiRecents = Array(emojiRecents.prefix(96)) }
        wordStore.set(emojiCounts, forKey: "bk_emoji_counts_v1")
        wordStore.set(emojiRecents, forKey: "bk_emoji_recents_v1")
        emojiStale = true   // v0.15: the cached ⭐ Top must rebuild
        topEmojisCache = nil   // v0.26: the slot's cache too
    }

    /// ⭐ Top (Brian's order): most used first, then recently used
    /// ones that are not already in the most-used list.
    private var topEmojisCache: [String]? = nil   // v0.26 audit fix
    private func topEmojis() -> [String] {
        if let c = topEmojisCache { return c }
        ensureEmojiUse()
        let most = emojiCounts.sorted { a, b in
            if a.value != b.value { return a.value > b.value }
            return (emojiRecents.firstIndex(of: a.key) ?? 999) < (emojiRecents.firstIndex(of: b.key) ?? 999)
        }.prefix(64).map { $0.key }
        let mostSet = Set(most)
        let rest = emojiRecents.filter { !mostSet.contains($0) }
        var combined = Array((most + rest).prefix(96))
        // v0.15 (Brian's screenshot): Top looked empty with only 2 of
        // his own — pad with starters until he has a full page (32).
        if combined.count < 32 {
            let starters = ["😀", "😂", "😍", "😎", "🤔", "👍", "❤️", "🔥", "🙏", "🎉", "😅", "🤓", "😊", "🥹", "😴", "🤯",
                            "👋", "🙂", "😉", "🤣", "😭", "😱", "🥰", "😋", "🙄", "💪", "🎂", "⚽", "🚗", "🐶", "🍔", "😴"]
            var seen = Set(combined)
            for st in starters where !seen.contains(st) {
                if combined.count >= 32 { break }
                seen.insert(st)
                combined.append(st)
            }
            topEmojisCache = combined
            return combined
        }
        if !combined.isEmpty { topEmojisCache = combined; return combined }
        return ["😀", "😂", "😍", "😎", "🤔", "👍", "❤️", "🔥", "🙏", "🎉", "😅", "🤓", "😊", "🥹", "😴", "🤯"]
    }

    private func emojiItems() -> [String] {
        if emojiSection == 0 { return topEmojis() }
        let cats = EmojiData.categories
        let i = min(max(0, emojiSection - 1), cats.count - 1)
        let start = cats[i].start
        let end = i + 1 < cats.count ? cats[i + 1].start : EmojiData.all.count
        return Array(EmojiData.all[start..<end])
    }

    private func buildEmoji() {
        // v0.14 (Brian): TWO rows of big category buttons where the
        // suggestion bar used to be — ⭐ Top first (most used, then
        // recent), then the 9 Unicode categories. 32 emojis per page.
        let items = emojiItems()
        let perPage = 32
        let pages = max(1, (items.count + perPage - 1) / perPage)
        emojiPage = min(max(0, emojiPage), pages - 1)

        let catDefs: [(String, String)] = [("⭐", "Top")] + EmojiData.categories.map { ($0.icon, $0.label) }
        for rowIdx in 0..<2 {
            let row = UIStackView()
            row.axis = .horizontal
            row.distribution = .fillEqually
            row.spacing = keyGap
            row.heightAnchor.constraint(equalToConstant: 36).isActive = true
            for i in (rowIdx * 5)..<min(rowIdx * 5 + 5, catDefs.count) {
                let b = UIButton(type: .system)
                b.setTitle("\(catDefs[i].0) \(catDefs[i].1)", for: .normal)
                b.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
                b.setTitleColor(keyTitleColor, for: .normal)
                b.backgroundColor = i == emojiSection ? UIColor.systemOrange.withAlphaComponent(0.35) : keyColor
                b.layer.cornerRadius = 8
                outline(b)
                b.tag = i
                b.addTarget(self, action: #selector(emojiCategoryTapped(_:)), for: .touchUpInside)
                row.addArrangedSubview(b)
            }
            mainStack.addArrangedSubview(row)
        }

        let slice = Array(items.dropFirst(emojiPage * perPage).prefix(perPage))
        for r in 0..<4 {
            let row = UIStackView()
            row.axis = .horizontal
            row.distribution = .fillEqually
            row.spacing = keyGap   // zero-gap tiling, like the letter keys
            row.heightAnchor.constraint(equalToConstant: keyRowH).isActive = true
            for c in 0..<8 {
                let idx = r * 8 + c
                let b = UIButton(type: .system)
                if idx < slice.count {
                    b.setTitle(slice[idx], for: .normal)
                    b.titleLabel?.font = .systemFont(ofSize: 26)
                    b.backgroundColor = keyColor
                    b.layer.cornerRadius = 12
                    outline(b)
                    b.addTarget(self, action: #selector(emojiTouchDown(_:)), for: .touchDown)
                    b.addTarget(self, action: #selector(emojiTouchUp(_:)), for: [.touchUpOutside, .touchCancel])
                    b.addTarget(self, action: #selector(emojiTapped(_:)), for: .touchUpInside)
                } else {
                    b.backgroundColor = .clear
                    b.isEnabled = false
                }
                row.addArrangedSubview(b)
            }
            mainStack.addArrangedSubview(row)
        }

        // Pager.
        let pager = UIStackView()
        pager.axis = .horizontal
        pager.distribution = .fillEqually
        pager.spacing = keyGap
        pager.heightAnchor.constraint(equalToConstant: 36).isActive = true
        pager.addArrangedSubview(stripButton("⬅", #selector(emojiPrevTapped)))
        let pageLabel = UILabel()
        pageLabel.text = "Page \(emojiPage + 1)/\(pages)"
        pageLabel.font = .systemFont(ofSize: 14, weight: .medium)
        pageLabel.textColor = .label
        pageLabel.textAlignment = .center
        pager.addArrangedSubview(pageLabel)
        pager.addArrangedSubview(stripButton("➡", #selector(emojiNextTapped)))
        mainStack.addArrangedSubview(pager)

        // Bottom row: ABC back, a space, and delete (hold repeats).
        let row = UIStackView()
        row.axis = .horizontal
        row.distribution = .fill
        row.spacing = keyGap
        row.heightAnchor.constraint(equalToConstant: keyRowH).isActive = true
        let abc = functionKey("ABC", action: #selector(showLetters))
        abc.widthAnchor.constraint(equalToConstant: 64).isActive = true
        row.addArrangedSubview(abc)
        // v0.35i (Brian): search emojis by name, right here.
        let searchBtn = functionKey("🔍", action: #selector(emojiSearchTapped))
        searchBtn.widthAnchor.constraint(equalToConstant: 64).isActive = true
        row.addArrangedSubview(searchBtn)
        let space = KeyButton(type: .system)
        space.setTitle("space", for: .normal)
        space.titleLabel?.font = .systemFont(ofSize: 16, weight: .regular)
        space.setTitleColor(keyTitleColor, for: .normal)
        paint(space, normal: keyColor, pressed: keyPressedColor)
        space.layer.cornerRadius = 12
        outline(space)
        addFlickHint(to: space)
        space.isSpaceKey = true   // v0.5: the flick works on this bar too
        space.onFlickDown = { [weak self] in self?.spaceFlickedToEnter() }
        space.addTarget(self, action: #selector(spaceTapped), for: .touchDown)
        // v0.9: the trackpad lives on this bar too.
        let spaceLP = UILongPressGestureRecognizer(target: self, action: #selector(spaceLongPressed(_:)))
        spaceLP.minimumPressDuration = 0.4
        space.addGestureRecognizer(spaceLP)
        row.addArrangedSubview(space)
        let del = deleteKey()
        del.widthAnchor.constraint(equalToConstant: 64).isActive = true
        addDeleteHold(to: del)
        row.addArrangedSubview(del)
        mainStack.addArrangedSubview(row)

        // Two category rows + pager make this page taller than letters
        // (and the suggestion bar is hidden here, which buys some back).
        heightConstraint.constant = kbBaseHeight + 84
    }

    @objc private func emojiCategoryTapped(_ sender: UIButton) {
        emojiSection = sender.tag
        emojiPage = 0
        // v0.18: without this, the v0.15 page cache reattaches the OLD
        // emoji page and the tap looks dead — category and page taps
        // must force a fresh buildEmoji, same as recordEmojiUse does.
        emojiStale = true
        buildKeyboard()
    }

    @objc private func emojiPrevTapped() {
        if emojiPage > 0 { emojiPage -= 1 }
        emojiStale = true   // v0.18: beat the page cache, see emojiCategoryTapped
        buildKeyboard()
    }

    @objc private func emojiNextTapped() {
        let pages = max(1, (emojiItems().count + 31) / 32)
        if emojiPage < pages - 1 { emojiPage += 1 }
        emojiStale = true   // v0.18: beat the page cache, see emojiCategoryTapped
        buildKeyboard()
    }

    @objc private func emojiTouchDown(_ sender: UIButton) {
        sender.backgroundColor = keyPressedColor
    }

    @objc private func emojiTouchUp(_ sender: UIButton) {
        sender.backgroundColor = keyColor
    }

    @objc private func emojiTapped(_ sender: UIButton) {
        sender.backgroundColor = keyColor
        tapCursorMoved = false   // v0.51i (T1): an emoji insert is a keystroke
        guard let e = sender.title(for: .normal) else { return }
        completeWord()          // the word before the emoji is finished
        localWord = ""
        pendingVariantKey = nil; pendingBaseChar = nil
        textDocumentProxy.insertText(e)
        recordEmojiUse(e)
        updateSuggestions()
        // Stay on the emoji page: Brian may want two or three in a row.
    }
    private func bottomRow(modeTitle: String, modeAction: Selector) -> UIStackView {
        let row = UIStackView()
        row.axis = .horizontal
        row.distribution = .fill
        row.spacing = keyGap   // v0.4 zero-gap tiling applies to this row too
        row.heightAnchor.constraint(equalToConstant: keyRowH).isActive = true

        // NO globe key (V1.3, Brian: "ese logo del mundo molesta"). It sat
        // in his left thumb's travel path and an accidental tap teleported
        // him to Apple's keyboard mid-word. iOS draws its own globe in the
        // chin below the keyboard, so switching still works when HE wants.
        let modeBtn = functionKey(modeTitle, action: modeAction)
        // V1.6 (Brian): the 123 button was much too big — shrink it so the
        // space bar can grow.
        modeBtn.widthAnchor.constraint(equalToConstant: 38).isActive = true
        row.addArrangedSubview(modeBtn)

        if mode == .letters {
            // v0.5 (Brian): the smiley button he missed — opens our own
            // emoji page. Its width comes out of the space bar.
            let emojiBtn = functionKey("☺", action: #selector(showEmoji))
            emojiBtn.titleLabel?.font = .systemFont(ofSize: 20)
            emojiBtn.widthAnchor.constraint(equalToConstant: 34).isActive = true
            row.addArrangedSubview(emojiBtn)
        }

        let comma = punctKey(",")
        comma.variants = [".", "?", "!", "¿", "¡"]
        addLongPress(to: comma)
        comma.widthAnchor.constraint(equalToConstant: 36).isActive = true
        row.addArrangedSubview(comma)

        let space = KeyButton(type: .system)
        space.setTitle("space", for: .normal)
        space.titleLabel?.font = .systemFont(ofSize: 16, weight: .regular)
        space.setTitleColor(keyTitleColor, for: .normal)
        paint(space, normal: keyColor, pressed: keyPressedColor)
        space.layer.cornerRadius = 12
        outline(space)
        space.haptic = .heavySpace
        space.isSpaceKey = true
        // v0.4: space no longer steals edge points — zero-gap tiling.
        // v0.79i (Brian's lag report, 2026-12-11): the
        // haptic target registers FIRST — touchDown
        // actions fire in registration order, and with
        // spaceTapped first the pulse waited for the
        // whole completion pipeline (correction +
        // persistence), later the longer the session.
        space.addTarget(self, action: #selector(keyTouchedDown(_:)), for: .touchDown)
        space.addTarget(self, action: #selector(spaceTapped), for: .touchDown)   // commit on contact, like the letters
        // v0.9: long-press space = trackpad (walk the cursor). The
        // corrector's switch moved to the app's Opciones page.
        let spaceLP = UILongPressGestureRecognizer(target: self, action: #selector(spaceLongPressed(_:)))
        spaceLP.minimumPressDuration = 0.4
        space.addGestureRecognizer(spaceLP)
        space.accessibilityLabel = "SPACE"
        typingKeys.append(space)
        // v0.5 (Brian): flick down on the bar = Enter.
        space.onFlickDown = { [weak self] in self?.spaceFlickedToEnter() }
        addFlickHint(to: space)   // v0.6: the hint finally ships
        row.addArrangedSubview(space)

        // v0.5 (Brian): THE RETURN KEY IS GONE. It was his danger zone
        // from day one (hit by accident when aiming for space or
        // delete); now the space bar runs to the right edge — where his
        // thumb lands anyway — and Enter lives in the downward flick on
        // the bar (see spaceFlickedToEnter). Flick only, no long-press
        // Enter: the long-press is the trackpad now (v0.9).
        //
        // v0.26 (Brian): …and now it can COME BACK, as HIS choice —
        // Editor → Enter. The space bar yields its right end to a ⏎
        // key and returns to a normal width; the flick keeps working.
        // v0.32i (Brian): the hide-the-keyboard BUTTON — his choice
        // in Editor -> Hide (Flick / Button / Both / Off), because
        // MyKeys' promise is the most customisable keyboard there
        // is. Small, at the space bar's right, and deliberately
        // NOTHING like ⏎: a keyboard glyph with a down chevron.
        // The Enter key, when on, keeps the right edge.
        if dismissMode == 1 || dismissMode == 2 {
            let hide = functionKey("⌨\u{FE0E}⌄", action: #selector(dismissButtonTapped))
            // v0.42i (Brian): the ⌨ text glyph still read MUY
            // chico — you could not tell it was a keyboard (his
            // second note on this button; v0.33i only raised the
            // font to 20). The button size stays 42, as he
            // asked; the ICON becomes Apple's own hide-keyboard
            // SF Symbol, drawn big. Fallback: the text glyph,
            // larger.
            if let sym = UIImage(systemName: "keyboard.chevron.compact.down",
                                 withConfiguration: UIImage.SymbolConfiguration(pointSize: 25, weight: .medium)) {
                hide.setTitle(nil, for: .normal)
                hide.setImage(sym, for: .normal)
                hide.tintColor = keyTitleColor
            } else {
                hide.titleLabel?.font = .systemFont(ofSize: 26)
            }
            hide.widthAnchor.constraint(equalToConstant: 42).isActive = true
            row.addArrangedSubview(hide)
        }
        // v0.69i (Brian): in an ACTION field (the host's
        // returnKeyType is search/go/send/...) the return
        // key EXISTS even with his Enter option off — a
        // keyboard that cannot submit a search sends its
        // user to Apple's, possibly for good (his words,
        // 2026-12-05). It wears the field's own face (see
        // styleReturnKey). In ordinary fields the shipped
        // ⏎ shows only when his option is on, exactly as
        // before. The trait snapshot is refreshed by
        // refreshReturnKey, which drops the page cache
        // and rebuilds when the type changes.
        let actionField = isActionReturnKeyType(fieldReturnKeyType)
        if enterKeyOn || actionField {
            let enter = functionKey("⏎", action: #selector(returnTapped))
            enter.tag = returnKeyTag
            if actionField {
                styleReturnKey(enter, for: fieldReturnKeyType)
                if textDocumentProxy.enablesReturnKeyAutomatically ?? false, proxyFieldIsEmpty() {
                    enter.alpha = 0.4   // dimmed while empty, still live
                }
            }
            enter.widthAnchor.constraint(equalToConstant: 54).isActive = true
            row.addArrangedSubview(enter)
        }

        return row
    }

    /// v0.6 (Brian): a thin dark outline on every key, so the gapless
    /// keys stay visually distinct. NO gaps come back — it's paint,
    /// not space. Layer-level, so the baked key images can't eat it.
    private func outline(_ b: UIButton) {
        b.layer.borderWidth = bordersOn ? 1 : 0
        b.layer.borderColor = UIColor.black.withAlphaComponent(0.55).cgColor
    }

    /// v0.6 (Brian): the ⏎↓ flick hint the v0.5 mockup promised and
    /// the code forgot — small, at the space bar's right end.
    private func addFlickHint(to space: KeyButton) {
        let hint = UILabel()
        hint.text = "⏎↓"
        hint.font = .systemFont(ofSize: 14, weight: .semibold)
        hint.textColor = .secondaryLabel
        hint.isUserInteractionEnabled = false
        hint.translatesAutoresizingMaskIntoConstraints = false
        space.addSubview(hint)
        NSLayoutConstraint.activate([
            hint.trailingAnchor.constraint(equalTo: space.trailingAnchor, constant: -12),
            hint.centerYAnchor.constraint(equalTo: space.centerYAnchor)
        ])
    }

    // MARK: - Variants strip

    @objc private func longPressed(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began, let b = gesture.view as? KeyButton, !b.variants.isEmpty else { return }
        showVariants(for: b)
    }

    private func showVariants(for button: KeyButton) {
        // v0.6: capture the strip's owner HERE, from the button itself,
        // and work out NOW whether its base char is verifiably the
        // document's last char. variantTapped trusts only this — never
        // the touch-down pending state, which v0.5's log proved can
        // point at the previous key when a touch-down goes unregistered.
        variantOwner = button
        variantExpected = nil
        if let base = button.accessibilityLabel {
            let context = textDocumentProxy.documentContextBeforeInput ?? ""
            if let last = context.last, fold(String(last)) == fold(base) {
                variantExpected = String(last)
            }
        }
        for arranged in variantStrip.arrangedSubviews {
            variantStrip.removeArrangedSubview(arranged)
            arranged.removeFromSuperview()
        }
        for variant in button.variants {
            let vb = UIButton(type: .system)
            vb.setTitle(variant, for: .normal)
            vb.titleLabel?.font = .systemFont(ofSize: 19, weight: .semibold)
            vb.setTitleColor(.label, for: .normal)
            vb.backgroundColor = .systemOrange.withAlphaComponent(0.30)
            vb.layer.cornerRadius = 8
            vb.addTarget(self, action: #selector(variantTapped(_:)), for: .touchUpInside)
            variantStrip.addArrangedSubview(vb)
        }
        let close = UIButton(type: .system)
        close.setTitle("✕", for: .normal)
        close.titleLabel?.font = .systemFont(ofSize: 18, weight: .bold)
        close.setTitleColor(.label, for: .normal)
        close.backgroundColor = .tertiarySystemBackground
        close.layer.cornerRadius = 8
        close.addTarget(self, action: #selector(hideVariants), for: .touchUpInside)
        variantStrip.addArrangedSubview(close)
        panelStrip.isHidden = true
        variantStrip.isHidden = false
        heightConstraint.constant = kbBaseHeight + 47
    }

    @objc private func hideVariants() {
        addingWord = false   // v0.12: the add-word strip is gone too
        variantStrip.isHidden = true
        panelStrip?.isHidden = true
        heightConstraint.constant = kbBaseHeight
        variantOwner = nil
        variantExpected = nil
    }

    @objc private func variantTapped(_ sender: UIButton) {
        guard let s = sender.title(for: .normal) else { return }
        // The base character was already inserted on touch-down (V1.5);
        // choosing a variant REPLACES it instead of adding a second char.
        // v0.4 defensive fix (Brian's bug: "á" also deleted the letter
        // BEFORE the a): delete only when the document's real last
        // character is exactly the base char this key inserted;
        // otherwise insert without deleting. Every outcome is logged
        // (VAR) so a recurrence is measurable instead of mysterious.
        // v0.6: delete ONLY the strip owner's own base char, captured
        // in showVariants and re-verified against the document right
        // now. If the base never landed (an unregistered touch-down),
        // expected is nil and the variant is inserted with NO delete —
        // by construction this can never eat a neighbour's letter.
        var deleted = false
        if variantOwner != nil, let exp = variantExpected,
           let last = (textDocumentProxy.documentContextBeforeInput ?? "").last,
           String(last) == exp {
            textDocumentProxy.deleteBackward()
            if !localWord.isEmpty { localWord.removeLast() }
            deleted = true
        }
        variantOwner = nil
        variantExpected = nil
        if logEnabled {
            logEvent(k: "VAR:" + s, m: deleted ? "var-fix" : "var-keep",
                     viewPoint: .zero, frame: nil)
        }
        pendingVariantKey = nil
        pendingBaseChar = nil
        insertTextSmart(s)
        hideVariants()
    }

    // MARK: - Suggestion engine

    /// The word currently being typed: the run of letters right before
    /// the cursor ("" right after a space or punctuation mark).
    private func currentWord() -> String {
        let context = textDocumentProxy.documentContextBeforeInput ?? ""
        var word = ""
        for ch in context.reversed() {
            if ch.isLetter { word.insert(ch, at: word.startIndex) } else { break }
        }
        return word
    }

    /// v0.30i: letters of the same word AFTER the cursor (empty when
    /// the cursor sits at the word's end, the normal typing case).
    private func wordSuffix() -> String {
        let after = textDocumentProxy.documentContextAfterInput ?? ""
        var word = ""
        for ch in after {
            if ch.isLetter { word.append(ch) } else { break }
        }
        return word
    }

    /// v0.30i (Brian): a suggestion wears the case of what he TYPED.
    /// After a period he starts with a capital, so "Manana" must
    /// offer "Mañana", not "mañana". His rule: grammar rules, NOT a
    /// second capitalised dictionary. ALL-CAPS typing -> ALL-CAPS
    /// offers.
    private func typedCaseForm(_ w: String) -> String {
        let t = localWord
        guard let f = t.first, f.isUppercase else { return w }
        if t.count >= 2 && t == t.uppercased() { return w.uppercased() }
        return w.prefix(1).uppercased() + w.dropFirst()
    }

    /// Count a word so the bar learns Brian's vocabulary.
    // v0.26 audit fix: learned/bigram stores used to serialize in
    // full on EVERY completed word. Now: mark dirty, flush at most
    // every 5 s and when the keyboard disappears.
    private var storeDirty = false
    private var lastStoreFlush = Date.distantPast
    /// v0.79i (Brian's lag report, 2026-12-11): store
    /// writes leave the touch path. Every persist
    /// snapshots its value types on the main thread
    /// (copy-on-write, cheap) and writes on this
    /// serial queue; the queue's order keeps the
    /// final state correct, and viewWillDisappear
    /// drains it synchronously so nothing strands.
    private let storeQueue = DispatchQueue(label: "mykeys.store", qos: .utility)
    private func markStoreDirty() {
        storeDirty = true
        if Date().timeIntervalSince(lastStoreFlush) > 5 { flushStores() }
    }
    private func flushStores() {
        guard storeDirty else { return }
        storeDirty = false
        lastStoreFlush = Date()
        let learnedSnap = learned, bigramsSnap = bigrams
        let store = wordStore, lk = learnedKey, bk = bigramKey
        storeQueue.async {
            store.set(learnedSnap, forKey: lk)
            store.set(bigramsSnap, forKey: bk)
        }
    }

    private func learn(_ w: String) {
        // v0.37i (Brian): automatic word learning is GONE. Until
        // now the keyboard quietly stored words no dictionary
        // knows once it had seen them twice — and a typo repeated
        // a few times looks exactly like a new word, so junk
        // could settle in as if it were his. His rule from here:
        // a word the dictionaries do not know enters ONLY
        // through his deliberate tap on its quoted chip, into
        // My Words; dictionary words need no learning, the
        // dictionary already has them. This hook stays for the
        // call sites and intentionally stores nothing.
    }

    /// v0.37i: a word the keyboard may remember on its own —
    /// it is in a dictionary, in the seeds, or in My Words
    /// because HE put it there.
    private func isKnownWord(_ w: String) -> Bool {
        let f = fold(w)
        return foldedESSet.contains(f) || foldedENSet.contains(f)
            || foldedSeeds.contains(f)
            || personal.contains(where: { fold($0) == f })
    }

    /// A word was just completed (space / punctuation / return): first
    /// let the prudent corrector judge it, then learn the FINAL form —
    /// a corrected word reinforces its correction, and the raw typo is
    /// never learned.
    /// A word was just completed (space / punctuation / return): first
    /// let the prudent corrector judge it, then learn the FINAL form —
    /// a corrected word reinforces its correction, and the raw typo is
    /// never learned.
    /// v0.45i: on a SPACE completion the pair judge (pairFix) speaks
    /// first — it sees the previous word, which autoFix never does.
    /// If no pair rule fires, autoFix runs exactly as before.
    private func completeWord(viaSpace: Bool = false, punct: Character? = nil) {
        let w = localWord
        guard w.count >= 2 else {
            // v0.80i (LABLOG entry #56): a 1-letter
            // completion (y/a/o) still gives pattern
            // 12's retro its N+1 — retro-only frames
            // fire at "y" instead of one word later.
            // Retro chain only: the 1-letter word's
            // own diary/learn/forward paths stay as
            // they were (skipped), gates identical.
            if w.count == 1, prudentEnabled,
               let retro12 = pattern12Retro(typed: w, punct: punct) {
                diaryRetroLine(typed: retro12.diaryTyped, final: retro12.diaryFinal)
                pendingUndo = (original: retro12.original,
                               corrected: retro12.corrected)
                pendingUndoForms = nil
                pendingPairKey = nil
                pendingPatternFrame = retro12.frameKey
                if retro12.prevIsCandidate {
                    lastCompletedWord = retro12.diaryFinal
                }
            }
            return
        }
        var final = w
        var pairOutcome: PairFix? = nil
        // v0.72i (LABLOG entry #43): a pattern-7 retro
        // fire's diary line, held until the completion's
        // own line is written (the retro fix belongs to
        // the PREVIOUS word; its F line precedes this
        // word's line, as the fix happened first).
        var retroDiary: (typed: String, final: String)? = nil
        // v0.58i (diagnostics): the diary's view of this
        // completion — three locals set exactly where
        // pendingUndo is set, read once at the end. The
        // diary OBSERVES the outcome; it never feeds it.
        var diaryKind: DiaryKind = .none
        var diaryTyped = w
        var diaryFinal = w
        if prudentEnabled {
            if viaSpace, let pair = pairFix(for: w) {
                pairOutcome = pair
                final = pair.finalText
                diaryKind = pair.feedWords != nil ? .split : .join
                diaryTyped = pair.originalText
                diaryFinal = pair.finalText
                pendingUndo = (original: pair.originalText, corrected: pair.finalText)
                pendingUndoForms = pair.blacklist
                pendingPairKey = nil
                pendingPatternFrame = nil
            } else {
                // v0.72i (LABLOG entry #43): pattern 7's
                // retro branch — at THIS word's space
                // completion, the previous word may be a
                // group-(b) contraction form whose
                // deciding verb is the word just typed
                // ("tomorrow ill go": "go" decides "ill").
                // It runs after pairFix declines and
                // before autoFix judges this word, mirrors
                // applyPairJoin's rewrite, and sets
                // pendingUndo over both words. This word
                // is then judged exactly as before (a
                // fire on it replaces the retro undo
                // offer — one undo chip, the newest fix).
                // v0.76i (LABLOG entry #49): pattern
                // 8's retro takes the same seat, first
                // — its folds are disjoint from pattern
                // 7's, and one retro fire per completion
                // keeps the undo chip unambiguous. It
                // runs on punctuation completions too:
                // the deciding word may end the
                // sentence ("no se que quieres.").
                // v0.77i (LABLOG entries #51-#53):
                // the retro chain grows — sé first
                // (its fire lets pattern 8's A2 read
                // the accented prev1Surf: the
                // co-fire), then pattern 8, pattern
                // 9, the lock-yield v3 retro and
                // the TF-early retro, then pattern
                // 7. One retro fire per completion
                // keeps the undo chip unambiguous,
                // the sé+qué co-fire excepted (one
                // combined undo spans both).
                var retroFired = false
                var seSpan: (start: Int, frameKey: String)? = nil
                let preRetroCtx = textDocumentProxy.documentContextBeforeInput
                if let se = seRetro(typed: w, punct: punct) {
                    diaryRetroLine(typed: se.diaryTyped, final: se.diaryFinal)
                    pendingUndo = (original: se.original, corrected: se.corrected)
                    pendingUndoForms = nil
                    pendingPairKey = nil
                    pendingPatternFrame = se.frameKey
                    seSpan = (se.start, se.frameKey)
                    if se.prevIsCandidate { lastCompletedWord = se.diaryFinal }
                    retroFired = true
                }
                if let retro8 = pattern8Retro(typed: w, punct: punct) {
                    retroDiary = (typed: retro8.diaryTyped, final: retro8.diaryFinal)
                    if let seSpan, let pre = preRetroCtx,
                       let now = textDocumentProxy.documentContextBeforeInput {
                        // The co-fire: one undo spans
                        // the earlier of the two edits
                        // through the typed word, both
                        // frames blacklisted. (The sé
                        // swap is length-preserving, so
                        // both starts read on the same
                        // pre-edit context.)
                        let start8 = pre.count - retro8.original.count
                        let spanStart = min(seSpan.start, start8)
                        let preChars = Array(pre), nowChars = Array(now)
                        pendingUndo = (original: String(preChars[spanStart...]),
                                       corrected: String(nowChars[spanStart...]))
                        pendingPatternFrame = seSpan.frameKey + "\u{2}" + retro8.frameKey
                    } else {
                        pendingUndo = (original: retro8.original,
                                       corrected: retro8.corrected)
                        pendingPatternFrame = retro8.frameKey
                    }
                    pendingUndoForms = nil
                    pendingPairKey = nil
                    if retro8.prevIsCandidate {
                        lastCompletedWord = retro8.diaryFinal
                    }
                    retroFired = true
                }
                if !retroFired, let retro9 = pattern9Retro(typed: w, punct: punct) {
                    if retro9.joined {
                        diaryRetroLine(typed: retro9.diaryTyped, final: retro9.diaryFinal,
                                       kind: .join)
                    } else {
                        retroDiary = (typed: retro9.diaryTyped, final: retro9.diaryFinal)
                    }
                    pendingUndo = (original: retro9.original,
                                   corrected: retro9.corrected)
                    pendingUndoForms = nil
                    pendingPairKey = nil
                    pendingPatternFrame = retro9.frameKey
                    if retro9.prevIsCandidate {
                        lastCompletedWord = retro9.diaryFinal
                    }
                    retroFired = true
                }
                // v0.78i (LABLOG entry #54): pattern
                // 11's retro takes the seat after
                // pattern 9 — grammar before the
                // lock-yield/TF-early retros, one
                // retro fire per completion.
                if !retroFired, let retro11 = pattern11Retro(typed: w, punct: punct) {
                    retroDiary = (typed: retro11.diaryTyped, final: retro11.diaryFinal)
                    pendingUndo = (original: retro11.original,
                                   corrected: retro11.corrected)
                    pendingUndoForms = nil
                    pendingPairKey = nil
                    pendingPatternFrame = retro11.frameKey
                    if retro11.prevIsCandidate {
                        lastCompletedWord = retro11.diaryFinal
                    }
                    retroFired = true
                }
                // v0.79i (LABLOG entry #55): pattern
                // 12's retro — the disagreeing
                // adjective re-judged with its next
                // word typed (A3's noun included).
                if !retroFired, let retro12 = pattern12Retro(typed: w, punct: punct) {
                    retroDiary = (typed: retro12.diaryTyped, final: retro12.diaryFinal)
                    pendingUndo = (original: retro12.original,
                                   corrected: retro12.corrected)
                    pendingUndoForms = nil
                    pendingPairKey = nil
                    pendingPatternFrame = retro12.frameKey
                    if retro12.prevIsCandidate {
                        lastCompletedWord = retro12.diaryFinal
                    }
                    retroFired = true
                }
                // v0.81i (LABLOG entry #57): the
                // narrative register — a sentence-
                // initial paradigm twin re-judged
                // when its determiner lands.
                if !retroFired, let retroReg = narrativeRegisterRetro(typed: w, punct: punct) {
                    retroDiary = (typed: retroReg.diaryTyped, final: retroReg.diaryFinal)
                    pendingUndo = (original: retroReg.original,
                                   corrected: retroReg.corrected)
                    pendingUndoForms = nil
                    pendingPairKey = nil
                    pendingPatternFrame = retroReg.frameKey
                    if retroReg.prevIsCandidate {
                        lastCompletedWord = retroReg.diaryFinal
                    }
                    retroFired = true
                }
                // v0.81i (LABLOG entry #57): the
                // len-3 deep-junk arbitration —
                // mos-class junk re-judged with
                // its next word typed.
                if !retroFired, let retroMos = mosArbitrationRetro(typed: w, punct: punct) {
                    diaryRetroLine(typed: retroMos.diaryTyped, final: retroMos.diaryFinal,
                                   kind: .fix(.sh))
                    pendingUndo = (original: retroMos.original,
                                   corrected: retroMos.corrected)
                    pendingUndoForms = nil
                    pendingPairKey = nil
                    pendingPatternFrame = retroMos.frameKey
                    if retroMos.prevIsCandidate {
                        lastCompletedWord = retroMos.diaryFinal
                    }
                    retroFired = true
                }
                if !retroFired, let ly = lockYieldRetro(typed: w, punct: punct) {
                    diaryRetroLine(typed: ly.diaryTyped, final: ly.diaryFinal,
                                   kind: .fix(.ed))
                    pendingUndo = (original: ly.original, corrected: ly.corrected)
                    pendingUndoForms = [ly.fold]
                    pendingPairKey = nil
                    pendingPatternFrame = nil
                    if ly.prevIsCandidate { lastCompletedWord = ly.diaryFinal }
                    retroFired = true
                }
                if !retroFired, let tf = tfEarlyRetro(typed: w, punct: punct) {
                    diaryRetroLine(typed: tf.diaryTyped, final: tf.diaryFinal,
                                   kind: .fix(.tf))
                    pendingUndo = (original: tf.original, corrected: tf.corrected)
                    pendingUndoForms = [tf.fold]
                    pendingPairKey = nil
                    pendingPatternFrame = nil
                    if tf.prevIsCandidate { lastCompletedWord = tf.diaryFinal }
                    retroFired = true
                }
                if !retroFired, viaSpace, let retro = pattern7Retro(typed: w) {
                    retroDiary = (typed: retro.original, final: retro.surface)
                    pendingUndo = (original: retro.original + " " + w,
                                   corrected: retro.surface + " " + w)
                    pendingUndoForms = nil
                    pendingPairKey = nil
                    pendingPatternFrame = retro.frameKey
                    // The bigram chain now stands on the
                    // retro surface, so noteCompleted
                    // below feeds (surface -> this word).
                    lastCompletedWord = retro.surface
                }
                // v0.47i: the judge now reports WHY it
                // refused (autoFixDetailed) — pair memory
                // becomes the third branch, consulted only
                // when both shipped judges returned nothing
                // AND the refusal was at the candidate
                // stage (never when a guard refused).
                let judged = autoFixDetailed(for: w, punct: punct)
                if let fixed = judged.fix {
                    // v0.71i (LABLOG entry #41): a pattern
                    // fire records its frame BEFORE the
                    // swap — afterwards the document ends
                    // with the fixed word and the frame's
                    // previous token is no longer readable
                    // the same way.
                    let patternFrame = judged.channel == .pt
                        ? (p8StashedFrameKey ?? p9StashedFrameKey
                           ?? p11StashedFrameKey ?? p12StashedFrameKey
                           ?? (contextFoldedTokens(before: w).last ?? "") + "\u{1}" + fold(w))
                        : nil
                    p8StashedFrameKey = nil
                    p9StashedFrameKey = nil
                    p11StashedFrameKey = nil
                    p12StashedFrameKey = nil
                    replaceCurrentWord(with: fixed)
                    final = fixed
                    diaryKind = .fix(judged.channel ?? .ed)
                    diaryFinal = fixed
                    pendingUndo = (original: w, corrected: fixed)
                    pendingUndoForms = nil
                    pendingPairKey = nil
                    pendingPatternFrame = patternFrame
                    // (v0.2: the corrector's old double-tick haptic is gone —
                    // haptics are space-only now. The corrector is parked anyway.)
                } else if judged.refusal == .noCandidate || judged.refusal == .margin {
                    if let memFixed = pairMemoryFire(for: w) {
                        replaceCurrentWord(with: memFixed)
                        final = memFixed
                        diaryKind = .memory
                        diaryFinal = memFixed
                        pendingUndo = (original: w, corrected: memFixed)
                        pendingUndoForms = nil
                        pendingPairKey = pairKey(typedFold: fold(w), chosenFold: fold(memFixed))
                        pendingPatternFrame = nil
                    } else if let sufFixed = suffixTildeFix(for: w) {
                        // v0.72i (LABLOG entry #44): the
                        // -ción suffix stage, consulted
                        // only after pair memory (Brian's
                        // own teaching keeps precedence)
                        // on the same candidate-stage
                        // refusal. Channel .tf; the undo
                        // blacklists the fold via the
                        // standard path.
                        replaceCurrentWord(with: sufFixed)
                        final = sufFixed
                        diaryKind = .fix(.tf)
                        diaryFinal = sufFixed
                        pendingUndo = (original: w, corrected: sufFixed)
                        pendingUndoForms = nil
                        pendingPairKey = nil
                        pendingPatternFrame = nil
                    }
                }
            }
        }
        // v0.72i (LABLOG entry #45): the early-¿ mark
        // stage — when a sentence opens with a priced
        // interrogative frame, the opening mark (with
        // the interrogative's tilde and the sentence
        // capital) lands at word 2, before the closing
        // key is reached. It fires only on a
        // fold-preserving outcome (TF/TP/PT or no fix):
        // a rescued second word is not evidence yet,
        // and mechanism (a) backstops at the closing
        // key. Pair outcomes never reach it.
        var markFed = false
        if prudentEnabled, pairOutcome == nil,
           let mk = markEarlyFrame(final: final, diaryKind: diaryKind) {
            for _ in 0..<(final.count + 1 + mk.w1Typed.count) {
                textDocumentProxy.deleteBackward()
            }
            textDocumentProxy.insertText(mk.finalText)
            localWord = mk.finalText
            pendingUndo = (original: mk.original, corrected: mk.finalText)
            pendingUndoForms = nil
            pendingPairKey = nil
            pendingPatternFrame = "mark¿\u{1}" + mk.kind
            diaryKind = .fix(.pt)
            diaryTyped = mk.original
            diaryFinal = mk.finalText
            final = mk.finalText
            noteCompleted(mk.w1Final)
            noteCompleted(mk.w2Final)
            markFed = true
        }
        learn(final)
        if let pair = pairOutcome {
            if let feed = pair.feedWords {
                // A split: both halves really follow each other
                // (and the first follows the word before them).
                for f in feed { noteCompleted(f) }
            } else {
                // A join: two words became one — the pair count
                // that would feed it (previous word -> joined)
                // never happened, so only the chain moves on.
                lastCompletedWord = final
            }
        } else if !markFed {
            // v0.77i (LABLOG entry #51): a pattern-9
            // SPLIT final is two words — feed both
            // halves to the bigram chain, as a pair
            // split does.
            for f in final.split(separator: " ") { noteCompleted(String(f)) }
        }
        // v0.58i (diagnostics): the diary records the
        // outcome LAST, after learn/noteCompleted — it
        // observes what the corrector did, never feeds it.
        // v0.72i: a retro fire's F line precedes this
        // completion's line (the previous word's fix
        // happened first) and bumps the fix counter
        // like any F line.
        if let retroDiary {
            diaryRetroLine(typed: retroDiary.typed, final: retroDiary.final)
        }
        diaryComplete(typed: diaryTyped, final: diaryFinal, kind: diaryKind)
    }

    /// v0.33i (Brian's standard rebuild): the autocorrect judge,
    /// written from zero on the AOSP model — the SAME price list
    /// and frequency scores the suggestion chips use. Rules:
    /// 1. A word that EXISTS is never touched: both dictionaries
    ///    (30k words each since v0.33i), his seeds, his pinned
    ///    words, anything he has completed twice.
    /// 2. A word he once reverted via the undo chip is never
    ///    touched again.
    /// 3. The fix must be exactly ONE edit away, must not merely
    ///    extend what he typed (completions are the chips' job),
    ///    and must WIN CLEARLY — a runner-up within 6 points
    ///    means the keyboard keeps its hands off (4 points for
    ///    a dropped-letter fix since v0.44i).
    /// 4. A learned word may only supply a fix when a dictionary
    ///    backs it or he uses it a lot (5+) — trusting a stray
    ///    learned word is how the old engine turned his "ícono"
    ///    into "cono" (the 10k list did not even contain "icono",
    ///    so a real word was judged a typo).
    /// v0.47i (pair memory — Corrector Lab design §3.2): WHY
    /// the judge refused. Pair memory may speak only when
    /// the refusal happened at the candidate stage
    /// (.noCandidate / .margin), never when a guard refused.
    private enum FixRefusal { case fixed, guardRefusal, noCandidate, margin }

    /// v0.58i (diagnostics, spec §2.4.1): WHICH stage of
    /// the judge produced a fix — carried out of
    /// autoFixDetailed purely as a label for the
    /// correction diary. No score, guard or margin ever
    /// reads it; it changes no decision.
    private enum FixChannel {
        case tp, pt, sh, tf, tw, ed
        var code: String {
            switch self {
            case .tp: return "TP"
            case .pt: return "PT"
            case .sh: return "SH"
            case .tf: return "TF"
            case .tw: return "TW"
            case .ed: return "ED"
            }
        }
    }

    /// The judge, with its refusal classified. This is the
    /// old autoFix body with every return labelled — same
    /// guards, same pools, same scores, same margins, same
    /// fixes. autoFix (below) keeps the old shape for any
    /// caller that only wants the word. v0.58i: a third
    /// element, channel, labels WHICH stage fixed the word
    /// (nil on refusals) for the correction diary — the
    /// label rides out, nothing else moves.
    private func autoFixDetailed(for w: String, punct: Character? = nil) -> (fix: String?, refusal: FixRefusal, channel: FixChannel?) {
        let fw = fold(w)
        // v0.43i fix (Corrector Lab, 2026-12-04): the tilde PATCH
        // runs BEFORE the length guard below — four patch words
        // have 3 letters (asi, ahi, dia, mio) and the guard was
        // silently killing them. The patch is a word-by-word
        // decision by Brian, not an edit guess, so it is safe at
        // any length. The edit-based fixer keeps its guard.
        if !noCorrect.contains(fw), let t = tildePatch(for: w, folded: fw) { return (t, .fixed, .tp) }
        // v0.77i (LABLOG entry #53): TF-early — the
        // 46 len-3 diacritic folds tildeFix's length
        // guard locked out (mia, tio, via...), judged
        // at the patch's seat under G1 + G2v3 + the
        // capital gate + the language roads. What
        // the forward roads cannot decide defers to
        // the N+1 retro (tfEarlyRetro).
        if !noCorrect.contains(fw), let t = tfEarlyFix(for: w, folded: fw) { return (t, .fixed, .tf) }
        // v0.48i (Corrector Lab Phase 3): the two enumerable
        // context patterns — their own stage beside the
        // tilde patch, before the length guard (pattern 2's
        // hand list holds a 3-letter word, "fea") and before
        // the dictionary guard below (both patterns swap
        // words that DO exist — arreglé, larga — because
        // the sentence around them says so). A pattern fire
        // is a fix like any other here: replaceCurrentWord
        // swaps it, the undo chip offers his original.
        // v0.71i (LABLOG entry #41): the stage no longer
        // sits behind the fold-level noCorrect — a
        // tildeFix undo's fossil entry ("papas", S75) was
        // silently gating every pattern. The stage now
        // answers to its own frame-level blacklist
        // (patternBlacklist): reverting a pattern fire
        // blacklists that frame, not the word family.
        if let p = patternContextFix(for: w, folded: fw, punct: punct) { return (p, .fixed, .pt) }
        guard w.count >= 4 else {
            // v0.52i (Corrector Lab Phase 4, LABLOG entry
            // #20): below the length guard, the context-
            // gated short-word path gets its say — see
            // shortWordFix. Any refusal there returns the
            // same .guardRefusal this guard has always
            // returned for short words, so pair memory and
            // every other caller see v0.51i behaviour
            // unless the new stage actually fires.
            if let s = shortWordFix(for: w, folded: fw) { return (s, .fixed, .sh) }
            // v0.77i (LABLOG entry #52): the len-3
            // lock-yield — a list-valid 3-letter
            // fold (von) yields only through the
            // fit road toward a top-20 winner. The
            // refusal stays a guard refusal.
            if foldedESSet.contains(fw) || foldedENSet.contains(fw),
               let y = lockYieldFix(for: w, folded: fw) { return (y, .fixed, .ed) }
            return (nil, .guardRefusal, nil)
        }
        // All-caps words are acronyms and intentions, not typos.
        if w == w.uppercased() { return (nil, .guardRefusal, nil) }
        // v0.42i (Brian): a word missing only its tilde folds
        // exactly like the real word, so the dictionary guard
        // below would call it valid and never fix it. The tilde
        // check runs FIRST (the never-correct list still wins:
        // undoing a tilde swap blacklists the word for good).
        if !noCorrect.contains(fw), let t = tildeFix(for: w, folded: fw, prev: contextFoldedTokens(before: w)) { return (t, .fixed, .tf) }
        // v0.50i (Corrector Lab Phase 4, LABLOG entry
        // #16): the scrambled-twin stage — exactly where
        // the lab puts it, after tildeFix and before the
        // valid-word guard that would otherwise protect
        // the English reading. See scrambledTwinFix.
        if !noCorrect.contains(fw), let t = scrambledTwinFix(for: w, folded: fw) { return (t, .fixed, .tw) }
        if foldedESSet.contains(fw) || foldedENSet.contains(fw) {
            // v0.76i (LABLOG entry #49, Part C): the
            // cross-language lock-yield. A list-valid
            // word that belongs to the OTHER language
            // (perp, EN slang one edit from pero)
            // loses its lock inside a decisive
            // sentence of this one — and only toward
            // a top-100 word of this language, behind
            // the validity shield, the F-J field, a
            // +2.0 surcharge and the #47 stand-downs.
            // Diary guard bench: 0 true wrongs; the
            // refusal stays a guard refusal, so pair
            // memory never speaks over a valid word.
            if let y = lockYieldFix(for: w, folded: fw) { return (y, .fixed, .ed) }
            return (nil, .guardRefusal, nil)
        }
        if foldedSeeds.contains(fw) { return (nil, .guardRefusal, nil) }
        if personal.contains(where: { fold($0) == fw }) { return (nil, .guardRefusal, nil) }
        for (surface, count) in learned where count >= 2 && fold(surface) == fw { return (nil, .guardRefusal, nil) }
        if noCorrect.contains(fw) { return (nil, .guardRefusal, nil) }
        // v0.72i (LABLOG entry #44): the edit-based
        // verdict lives in edVerdict below, shared
        // with the -ción suffix stage's core-share
        // gate — one scoring, one margin rule, two
        // readers. Behaviour here is unchanged.
        let v = edVerdict(for: w, folded: fw)
        // v0.77i (LABLOG entry #53): ED2 — the
        // two-neighbour-substitution admission,
        // consulted only on the shipped chain's
        // candidate-stage refusals (considwrable-
        // mwnte's class: two graze slips in one
        // long word). A fire here is an ED fire;
        // a refusal stands for pair memory.
        if v.fix == nil, v.refusal == .noCandidate || v.refusal == .margin {
            if let e2 = ed2Fix(for: w, folded: fw, oneBest: v.oneBest, oneFolds: v.oneFolds) {
                return (e2, .fixed, .ed)
            }
            // v0.79i (LABLOG entry #55): ED2x — mixed
            // two-edit pairs (sub+transp, transp+ins,
            // sub+ins), moviemnto's class, consulted
            // on the same candidate-stage refusals
            // after ED2 declines.
            if let e2x = ed2xFix(for: w, folded: fw, oneBest: v.oneBest, oneFolds: v.oneFolds) {
                return (e2x, .fixed, .ed)
            }
        }
        // v0.80i (LABLOG entry #56): the bkanco
        // agreement rescue — a pure margin refusal
        // (the margin verdict itself failed; judged
        // fires silenced by S2/V1/stand-downs keep
        // their silence) whose best candidate is an
        // adjective-family form the frame flips.
        // Grammar before statistics: the seat sits
        // before pair memory, which reads the
        // refusal only when the rescue declines.
        if v.fix == nil, v.refusal == .margin,
           !v.marginFires, !v.standDown,
           let r = p12AgreementRescue(for: w, outcome: v) {
            return (r, .fixed, .pt)
        }
        return (v.fix, v.refusal, v.channel)
    }

    /// v0.76i (LABLOG entry #49, Part C v2): the
    /// lock-yield's gates before the ED field runs
    /// — decisive W3D2 vote, belonging (dom-rank
    /// absent or >= 10,000, other-rank <= 30,000,
    /// ratio >= 5), the dom-validity shield, and
    /// Principle #1 (seeds, My Words, learned and
    /// the never-correct list keep the lock). The
    /// field itself (edVerdict, lockYield: true)
    /// adds the +2.0 surcharge, the winner-rank
    /// gate (dom-rank <= 100 and dom-assigned) and
    /// the #47 stand-downs unchanged.
    private func lockYieldFix(for w: String, folded fw: String) -> String? {
        guard lang == "bi", fw.count >= 3 else { return nil }
        if w == w.uppercased() { return nil }
        if foldedSeeds.contains(fw) { return nil }
        if personal.contains(where: { fold($0) == fw }) { return nil }
        for (surface, count) in learned where count >= 2 && fold(surface) == fw {
            return nil
        }
        if noCorrect.contains(fw) { return nil }
        guard let dom = edDominantLang(before: w) else { return nil }
        return lockYieldV3(typed: w, folded: fw, dom: dom,
                           prev: previousWord(before: w).map { fold($0) },
                           nxt: nil)
    }

    /// v0.77i (LABLOG entry #52): lock-yield v3.
    /// The plain road is v2 widened to K3 (the
    /// belonging ratio 5 -> 3): edVerdict's
    /// lockYield verdict (margin +2.0 surcharge,
    /// R_W100 winner gate, stand-downs). The fit
    /// road releases a margin-failed field when
    /// DEEP40 pair evidence separates winner
    /// from runner-up 4x at >= 50 — prev-side at
    /// the word's own completion, next-side at
    /// the N+1 retro (fora) — toward a dom-rank
    /// <= 300 winner; len-3 folds yield ONLY
    /// through fit, toward a winner ranked
    /// <= 20 (von -> con), belonging replaced.
    /// Diary guard: 1 true wrong (typo>tipo,
    /// named residue); exposure 8 folds.
    private func lockYieldV3(typed w: String, folded fw: String, dom: String,
                             prev: String?, nxt: String?) -> String? {
        if dom == "es" {
            if BigramData.p8ShieldES.contains(fw) { return nil }
        } else if BigramData.p8ShieldEN.contains(fw) {
            return nil
        }
        let rd = (dom == "es" ? pairRankES : pairRankEN)[fw] ?? Int.max
        let ro = (dom == "es" ? pairRankEN : pairRankES)[fw] ?? Int.max
        let belonging = ro <= 30000 && rd >= 10000
            && (rd == Int.max || Double(rd) / Double(max(ro, 1)) >= 3.0)
        let out = edVerdict(for: w, folded: fw, lockYield: true, domOverride: dom)
        // Plain road (v2 at K3).
        if fw.count >= 4, belonging, let fix = out.fix { return fix }
        // Fit road: the margin verdict must have
        // refused (the lab's stage "margin"), the
        // stand-downs must not block the winner.
        guard out.hasField, !out.marginFires, !out.standDown,
              let winnerFold = out.winnerFold,
              let winnerSurface = out.winnerSurface else { return nil }
        if fw.count < 4 {
            guard let wr = out.winnerRank, wr <= 20 else { return nil }
        } else {
            guard belonging else { return nil }
            let wrd = (dom == "es" ? pairRankES : pairRankEN)[winnerFold] ?? Int.max
            let wro = (dom == "es" ? pairRankEN : pairRankES)[winnerFold] ?? Int.max
            guard wrd <= 300 && wrd < wro else { return nil }
        }
        var sides: [(Int, Int)] = []
        if let prev {
            sides.append((BigramData.deep40Count(prev, winnerFold),
                          out.runnerFold.map { BigramData.deep40Count(prev, $0) } ?? 0))
        }
        if let nxt {
            sides.append((BigramData.deep40Count(winnerFold, nxt),
                          out.runnerFold.map { BigramData.deep40Count($0, nxt) } ?? 0))
        }
        for (cw, cr) in sides where cw >= 50 && Double(cw) >= 4.0 * Double(max(cr, 1)) {
            var fixed = winnerSurface
            if let first = w.first, first.isUppercase {
                fixed = fixed.prefix(1).uppercased() + fixed.dropFirst()
            }
            return fixed
        }
        return nil
    }

    /// v0.77i (LABLOG entry #52): the lock-yield
    /// retro — at each completion, the sentence's
    /// locked folds are re-judged with the retro
    /// vote (folds before the candidate plus the
    /// next fold, the candidate excluded) and
    /// both fit sides in hand. The vote and the
    /// sides are final once the next fold
    /// exists, so a silent candidate never
    /// blocks a later one.
    private func lockYieldRetro(typed w: String, punct: Character?)
        -> (original: String, corrected: String, diaryTyped: String,
            diaryFinal: String, prevIsCandidate: Bool, fold: String)? {
        guard lang == "bi" else { return nil }
        guard let ctx = textDocumentProxy.documentContextBeforeInput,
              ctx.hasSuffix(w) else { return nil }
        let (tokens, _, _) = p8Sentence(ctx)
        guard tokens.count >= 2, tokens.last?.surf == w else { return nil }
        for i in 0..<(tokens.count - 1) {
            let tok = tokens[i]
            let fw = tok.fold
            guard fw.count >= 3, foldedESSet.contains(fw) || foldedENSet.contains(fw),
                  !foldedSeeds.contains(fw),
                  !personal.contains(where: { fold($0) == fw }),
                  !noCorrect.contains(fw),
                  !learned.contains(where: { $0.value >= 2 && fold($0.key) == fw }),
                  tok.surf != tok.surf.uppercased() || tok.surf == tok.surf.lowercased()
            else { continue }
            // Retro vote: folds before the candidate
            // plus the next fold.
            var voteTokens = tokens[..<i].map { $0.fold }
            voteTokens.append(tokens[i + 1].fold)
            var es = 0, en = 0
            for t in voteTokens {
                let rES = pairRankES[t] ?? Int.max
                let rEN = pairRankEN[t] ?? Int.max
                if rES < rEN { es += 1 } else if rEN < rES { en += 1 }
            }
            let dom: String?
            if es >= 3 && es - en >= 2 { dom = "es" }
            else if en >= 3 && en - es >= 2 { dom = "en" }
            else { dom = nil }
            guard let dom else { continue }
            guard let fixed = lockYieldV3(typed: tok.surf, folded: fw, dom: dom,
                                          prev: i > 0 ? tokens[i - 1].fold : nil,
                                          nxt: tokens[i + 1].fold)
            else { continue }
            let chars = Array(ctx)
            let suffix = String(chars[tok.end...])
            for _ in 0..<(chars.count - tok.start) {
                textDocumentProxy.deleteBackward()
            }
            textDocumentProxy.insertText(fixed + suffix)
            localWord = w
            return (original: tok.surf + suffix, corrected: fixed + suffix,
                    diaryTyped: tok.surf, diaryFinal: fixed,
                    prevIsCandidate: i == tokens.count - 2, fold: fw)
        }
        return nil
    }

    /// The edit-based verdict (autoFixDetailed's old
    /// tail, extracted v0.72i): candidate gathering,
    /// the margin rules and the twin-path arbitration,
    /// returning also the winning fold so the suffix
    /// stage's ED core-share gate can read WHICH word
    /// ED fired (a winner sharing the typed core
    /// corroborates the nominalisation; a mismatched
    /// winner refutes it). Callers must have passed
    /// the guards above — this helper judges only
    /// candidate-stage words.
    /// v0.77i: the ED field's entry and judgement
    /// types, lifted to type level so the margin
    /// arbiters, the stand-downs and lock-yield
    /// v3 read the same shapes edVerdict judges.
    private enum EDKind { case omission, insertion, transposition, substitution }
    private struct EDEntry {
        var word: String
        var score: Double
        var lang: String?
        var rank: Int?
        var kind: EDKind
        var dict: Bool { lang != nil }
    }
    private struct EDJudgement {
        var winner: EDEntry
        var runnerUp: EDEntry?
        var gap: Double
        var neededBase: Double
        var needed: Double
        var marginFires: Bool { gap >= needed }
    }

    /// v0.77i (LABLOG entries #52-#53): the ED
    /// outcome, widened so the lock-yield v3 roads
    /// and ED2 can read the judgement behind the
    /// verdict — winner/runner folds, the margin
    /// numbers, whether the #47 stand-downs block
    /// the winner, and ED2's one-edit competitor
    /// field (oneBest/oneFolds, computed only on
    /// the refusal paths ED2 reads).
    private struct EDOutcome {
        var fix: String? = nil
        var refusal: FixRefusal = .noCandidate
        var channel: FixChannel? = nil
        var winnerFold: String? = nil
        var winnerSurface: String? = nil
        var winnerRank: Int? = nil
        var runnerFold: String? = nil
        var gap: Double = 0
        var needed: Double = 0
        var neededBase: Double = 0
        var marginFires: Bool = false
        var hasField: Bool = false
        var standDown: Bool = false
        var winnerScore: Double = -1000
        var oneBest: Double = -1000
        var oneFolds: Set<String> = []
    }

    private func edVerdict(for w: String, folded fw: String, lockYield: Bool = false,
                           domOverride: String? = nil) -> EDOutcome {
        // v0.73i (Corrector Lab Phase 9, LABLOG entry
        // #46): the LANGUAGE-CONDITIONED ED field
        // (package F-J: AB20nr+S2+V1). When the
        // sentence-language vote is decisive (W3D2 —
        // edDominantLang below), the field is judged
        // in the sentence's language: dominant-
        // language substitution candidates are
        // admitted from the full 100k list (A), the
        // field is scored domprimary — a fold with a
        // dominant entry keeps only that entry, an
        // other-only fold is taxed 20 (B) — an
        // A-admitted deep substitution may win but
        // may not brake a shallow winner from the
        // runner-up seat (nr), a fire the shipped
        // field refused must clear its required
        // margin +2.0 (S2), and a dictionary winner
        // belonging solely to the other language is
        // vetoed to silence (V1, the v1 belonging
        // test shortCandLang already carries). An
        // undecided vote — and every single-language
        // mode — runs the shipped field unchanged.
        // The lab's gate: wrongs rise on none of the
        // six corpora (2,102R/244W vs base
        // 2,077R/258W); tikde fires tilde in its
        // Spanish frame, moscos falls silent instead
        // of firing moscow, scheduke still fires
        // schedule. Entries therefore carry the
        // lab's tags (lang, rank, kind); seeds, My
        // Words and learned words carry lang=nil and
        // pass through the conditioning untouched.
        var scored: [EDEntry] = []
        func consider(_ surface: String, _ base: Double, lang: String?, rank: Int?) {
            let cf = fold(surface)
            guard cf != fw, !(cf.hasPrefix(fw) && cf.count > fw.count + 1),
                  let cost = editCostOne(fw, cf) else { return }
            let kind: EDKind = cf.count > fw.count ? .omission
                : cf.count < fw.count ? .insertion
                : isTransposition(fw, cf) ? .transposition
                : .substitution
            scored.append(EDEntry(word: surface, score: base - cost,
                                  lang: lang, rank: rank, kind: kind))
        }
        for seed in seedWords { consider(seed, 95, lang: nil, rank: nil) }
        for p in personal { consider(p, 90, lang: nil, rank: nil) }
        for (surface, count) in learned {
            let sf = fold(surface)
            let backed = foldedESSet.contains(sf) || foldedENSet.contains(sf)
            guard backed || count >= 5 else { continue }
            consider(surface, 55 + min(25, Double(2 * count)), lang: nil, rank: nil)
        }
        let lists: [([String], String)] = lang == "en" ? [(WordLists.en, "en")]
            : lang == "bi" ? [(WordLists.es, "es"), (WordLists.en, "en")]
            : [(WordLists.es, "es")]
        for (list, tag) in lists {
            for (rank, word) in list.prefix(6000).enumerated() {
                consider(word, 40.0 * (1.0 - Double(rank) / Double(list.count)), lang: tag, rank: rank)
            }
            // v0.44i (Corrector Lab Phase 1): OMISSION fixes —
            // the word he meant carries exactly one letter he
            // dropped — are gathered from the FULL list, not
            // just the top 6000. A dropped letter in a less
            // common word (correcciones, ortografía) used to be
            // invisible to the corrector. The length pre-filter
            // keeps the scan cheap; every other edit type stays
            // in the top-6000 loop above.
            for (rank, word) in list.enumerated() where rank >= 6000 {
                guard word.count == fw.count + 1 else { continue }
                consider(word, 40.0 * (1.0 - Double(rank) / Double(list.count)), lang: tag, rank: rank)
            }
            // v0.49i (Corrector Lab Phase 4, LABLOG entry
            // #15): SUBSTITUTION fixes — the candidate
            // differs from what he typed in exactly one
            // letter — now search down to rank 30,000.
            // "parche" sits at ES rank 12,777, so parcge
            // used to find no candidate at all. The lab
            // swept the band before this shipped: to
            // 30,000 the wrong count DROPS on both corpora
            // (standard 33 -> 32, deep 38 -> 37) while the
            // deep corpus gains 105 fixes; the FULL list
            // was rejected (deep wrongs 38 -> 51, all of
            // the damage beyond rank 30,000). The shape
            // test is exact — same folded length, exactly
            // one letter position different: a
            // transposition (two positions) stays in the
            // top-6000 loop above, where the lab's kind
            // rule keeps it.
            for (rank, word) in list.enumerated() where rank >= 6000 && rank < 30000 {
                guard word.count == fw.count else { continue }
                let cf = fold(word)
                guard cf.count == fw.count else { continue }
                var diffs = 0
                for (a, b) in zip(fw, cf) where a != b {
                    diffs += 1
                    if diffs > 1 { break }
                }
                guard diffs == 1 else { continue }
                consider(word, 40.0 * (1.0 - Double(rank) / Double(list.count)), lang: tag, rank: rank)
            }
            // v0.64i (Corrector Lab entry #27, the ins30
            // lever — adopted by Muse under Brian's
            // autonomy grant): INSERTION fixes — the word
            // he meant is one letter SHORTER than what he
            // typed (he added a letter) — now search down
            // to rank 30,000, the same band substitution
            // got in v0.49i. "justamente" sits at ES rank
            // 6,205, so juestamente used to find no
            // candidate at all. The lab priced the trade
            // exactly: deep corpus +118 right with wrongs
            // flat, standard -9 right / +1 wrong, cases
            // and guards untouched; the FULL list was
            // rejected (deep wrongs 37 -> 47), and so was
            // every runner-up condition. The length
            // pre-filter mirrors the omission band above —
            // one letter shorter — and editCostOne inside
            // consider() decides whether the pair is truly
            // one edit away, at the shipped 7.2 price.
            for (rank, word) in list.enumerated() where rank >= 6000 && rank < 30000 {
                guard word.count == fw.count - 1 else { continue }
                consider(word, 40.0 * (1.0 - Double(rank) / Double(list.count)), lang: tag, rank: rank)
            }
        }
        // The judgement, shared by the shipped field
        // (the S2 surcharge reads its verdict) and the
        // conditioned field: winner, runner-up seat,
        // the kind margin and the same-stem relief,
        // exactly as shipped — plus, under a decisive
        // vote, the nr seat rule (an A-admitted deep
        // substitution may win, but may not brake a
        // shallow winner: the deep rivals A admits
        // crowd shallow winners' margins, and the
        // seat rule is what the lab priced against
        // that crowding).
        func judgeField(_ field: [EDEntry], dom: String?) -> EDJudgement? {
            guard let winner = field.max(by: { $0.score < $1.score }) else { return nil }
            let winnerFold = fold(winner.word)
            let winnerShallow = winner.rank == nil || winner.rank! < 30000
            let runnerUp = field.filter {
                fold($0.word) != winnerFold
                    && !(dom != nil && winnerShallow && $0.dict
                         && $0.kind == .substitution
                         && ($0.rank ?? 0) >= 30000 && $0.lang == dom)
            }.max(by: { $0.score < $1.score })
            // v0.44i (Corrector Lab Phase 1): a winning
            // OMISSION fix only needs to win by 4; every
            // other kind needs 6. v0.66i (LABLOG entry
            // #34): a winning TRANSPOSITION fix also
            // clears 4.0 — the last clean point of the
            // lab's sweep.
            let neededBase = (winner.kind == .omission
                              || winner.kind == .transposition) ? 4.0 : 6.0
            var needed = neededBase
            // v0.53i (Corrector Lab Phase 4, LABLOG
            // entry #18; Brian's ruling: "the sister
            // form beats the typo"): the SAME-STEM
            // margin rule — winner and runner-up
            // sharing a folded prefix of 4+ letters
            // drop the required margin to 2 (1.5 for
            // an omission winner).
            if let ru = runnerUp, sharedPrefixLength(winnerFold, fold(ru.word)) >= 4 {
                needed = winner.kind == .omission ? 1.5 : 2.0
            }
            return EDJudgement(winner: winner, runnerUp: runnerUp,
                               gap: winner.score - (runnerUp?.score ?? -1000),
                               neededBase: neededBase, needed: needed)
        }
        // v0.73i: the decisive vote, the A admission
        // and the B transform. The shipped margin
        // verdict is read BEFORE conditioning — the
        // S2 surcharge below compares against it.
        let dom: String? = domOverride ?? (lang == "bi" ? edDominantLang(before: w) : nil)
        var shippedFires = false
        if let dom {
            shippedFires = judgeField(scored, dom: nil)?.marginFires ?? false
            // (A) dominant-language substitution
            // candidates from the full list: the same
            // one-difference shape test the 6,000–30,000
            // band runs, over the deep band only, and
            // through the same consider guard.
            let domList = dom == "es" ? WordLists.es : WordLists.en
            for (rank, word) in domList.enumerated() where rank >= 30000 {
                guard word.count == fw.count else { continue }
                let cf = fold(word)
                guard cf.count == fw.count else { continue }
                var diffs = 0
                for (a, b) in zip(fw, cf) where a != b {
                    diffs += 1
                    if diffs > 1 { break }
                }
                guard diffs == 1 else { continue }
                consider(word, 40.0 * (1.0 - Double(rank) / Double(domList.count)), lang: dom, rank: rank)
            }
            // (B) domprimary scoring: a fold holding a
            // dominant entry survives only in that
            // entry; an other-only fold keeps its entry
            // as a brake, taxed 20 — finite taxation,
            // never exile (the #28–#30 lesson: exiled
            // entries were load-bearing witnesses).
            let domFolds = Set(scored.filter { $0.lang == dom }.map { fold($0.word) })
            scored = scored.compactMap { e in
                guard let l = e.lang else { return e }
                if domFolds.contains(fold(e.word)) {
                    return l == dom ? e : nil
                }
                var taxed = e
                taxed.score -= 20.0
                return taxed
            }
        }
        var out = EDOutcome()
        guard let j = judgeField(scored, dom: dom) else {
            fillOneEditField(&out, folded: fw, winnerScore: out.winnerScore)
            return out
        }
        let best = j.winner
        let bestFold = fold(best.word)
        let runnerUpEntry = j.runnerUp
        out.winnerFold = bestFold
        out.winnerScore = best.score
        out.winnerSurface = best.word
        out.winnerRank = best.rank
        out.runnerFold = runnerUpEntry.map { fold($0.word) }
        out.gap = j.gap
        out.needed = j.needed
        out.neededBase = j.neededBase
        out.marginFires = j.marginFires
        out.hasField = true
        out.standDown = edStandDowns(typed: w, folded: fw, winner: best, winnerFold: bestFold)
        // v0.57i (Corrector Lab Phase 6, LABLOG entries
        // #23-#24): the TWIN-PATH rule — sugrio's rule.
        // When the top two are separated by less than 3
        // and exactly one of them is a TWIN-PATH candidate
        // (see twinPathEntry: an omission whose surface is
        // its fold's only dictionary realization, and that
        // realization bears a diacritic — sugirió, reached
        // only through sugirio) while the other is a plain
        // rival (sufrió, a substitution: his typed g must
        // be discarded for an f), the score rivalry is too
        // close to judge and two arbiters decide instead
        // of the margin:
        //   (a) the PARADIGM BLOCK — if he nearly typed
        //       the twin target's own lemma (infinitive),
        //       he meant the lemma, not a conjugated twin
        //       (hablra is one edit from hablar), and the
        //       twin path is vetoed;
        //   (b) the BIGRAM FIT at R3 — otherwise the twin
        //       fires iff its pair count after the
        //       previous word beats the plain rival's by
        //       3x (an unattested rival counts as 1;
        //       both-zero stays silent).
        // The arbiters judge the rivalry BEFORE the margin
        // verdict below, because the reduced stem margins
        // above would otherwise pre-empt them inside this
        // domain (volvré's twin would fire unblocked;
        // extrañate's plain rival would fire over the
        // fit's winner) — entry #24's acceptance (9 fires
        // / 4 refusals over the measured class of 13) is
        // the device-true record this reproduces. Outside
        // this exact shape — gap under 3, one twin seat,
        // one plain seat — nothing here moves: the margin
        // verdict, stem rule included, stands as shipped.
        // v0.73i (LABLOG entry #46): under a decisive
        // vote the arbitration reads the CONDITIONED
        // top-2 — the same seats the margin verdict
        // below judges (the lab audited the twin
        // domain on the conditioned field: sugrio's
        // shape [sufrió, sugirió] stands, margin
        // silent, the fit deciding).
        if let ru = runnerUpEntry, best.score - ru.score < 3.0 {
            let bestTwin = twinPathEntry((word: best.word, score: best.score, dict: best.dict), typedFold: fw)
            let ruTwin = twinPathEntry((word: ru.word, score: ru.score, dict: ru.dict), typedFold: fw)
            if bestTwin != ruTwin {
                let twin = bestTwin ? best : ru
                let plain = bestTwin ? ru : best
                let twinFold = fold(twin.word)
                if twinLemmaBlocked(typedFold: fw, twinFold: twinFold) {
                    // (a) vetoed. If the twin held the
                    // winning seat, its fire dies with the
                    // veto — nobody fires on this rivalry.
                    // If it was the runner-up, the shipped
                    // margin verdict below stands for the
                    // winner, exactly as if the twin were
                    // not there to claim the word.
                    if bestTwin {
                        out.refusal = .margin
                        fillOneEditField(&out, folded: fw, winnerScore: out.winnerScore)
                        return out
                    }
                } else if twinFitConfirmed(typed: w, twinFold: twinFold,
                                           plainFold: fold(plain.word)) {
                    // (b) confirmed: the twin fires,
                    // whichever seat it held. v0.76i:
                    // under the lock-yield the +2.0
                    // surcharge prices every twin fire
                    // out (its gap is under 3 by
                    // construction) — the lab's judge
                    // applies the surcharge to the same
                    // fire, so the yield stays silent.
                    if lockYield {
                        out.refusal = .margin
                        fillOneEditField(&out, folded: fw, winnerScore: out.winnerScore)
                        return out
                    }
                    var fixed = twin.word
                    // Keep his capitalisation.
                    if let first = w.first, first.isUppercase {
                        fixed = fixed.prefix(1).uppercased() + fixed.dropFirst()
                    }
                    out.fix = fixed
                    out.refusal = .fixed
                    out.channel = .tw
                    out.winnerFold = twinFold
                    return out
                } else if bestTwin {
                    // The fit did not confirm: in its
                    // domain the twin fires only through
                    // the fit, so the reduced margins above
                    // must not smuggle it in.
                    out.refusal = .margin
                    fillOneEditField(&out, folded: fw, winnerScore: out.winnerScore)
                    return out
                }
                // Twin as runner-up and the fit silent: the
                // shipped margin verdict below stands.
            }
        }
        if !j.marginFires {
            // v0.77i (LABLOG entry #52): the margin
            // arbiters. When the margin verdict
            // refuses, three priced roads may still
            // release a fire — the estar+gerund
            // frame (mandndo), the gender-twin
            // arbitration (obviis) and the DEEP40
            // fit-release R2 (oase) — grammar
            // arbiters first, the statistical
            // release last, each reading the same
            // margin-failed judgement the lab
            // priced (judge_c's stage "margin").
            // Every arbiter fire still faces the
            // #47 stand-downs on its winner; the
            // twin-path domain above keeps its own
            // arbitration and is never overridden
            // here. Under the lock-yield the
            // arbiters stay out — v3's own fit road
            // is that population's priced release.
            if !lockYield,
               let arb = edMarginArbiter(typed: w, folded: fw, judgement: j) {
                let arbFold = fold(arb.word)
                if !edStandDowns(typed: w, folded: fw, winner: arb, winnerFold: arbFold) {
                    var fixed = arb.word
                    if let first = w.first, first.isUppercase {
                        fixed = fixed.prefix(1).uppercased() + fixed.dropFirst()
                    }
                    out.fix = fixed
                    out.refusal = .fixed
                    out.channel = .ed
                    out.winnerFold = arbFold
                    return out
                }
            }
            out.refusal = .margin
            fillOneEditField(&out, folded: fw, winnerScore: out.winnerScore)
            return out
        }
        // v0.76i (LABLOG entry #49, Part C): the
        // lock-yield surcharge — a valid word's
        // lock yields only to a fire clearing its
        // required margin +2.0 (perp's gap 9.85
        // against 6.0; +4.0 was priced and kills
        // the specimen).
        if lockYield && j.gap < j.needed + 2.0 {
            out.refusal = .margin
            fillOneEditField(&out, folded: fw, winnerScore: out.winnerScore)
            return out
        }
        if let dom {
            // (S2) the conditioned-release surcharge: a
            // fire the shipped field refused must clear
            // its required margin +2.0 on the
            // conditioned gap — the tax releases real
            // fixes and accent-form wrongs together
            // (dnde→dónde for donde), and the surcharge
            // is what the lab priced against exactly
            // those releases.
            if !shippedFires && j.gap < j.neededBase + 2.0 {
                out.refusal = .margin
                fillOneEditField(&out, folded: fw, winnerScore: out.winnerScore)
                return out
            }
            // (V1) the winner veto: a dictionary winner
            // assigned solely to the other language by
            // the v1 belonging test is refused to
            // silence — the runner-up is never crowned
            // in its place.
            if best.dict {
                let other = dom == "es" ? "en" : "es"
                if shortCandLang(bestFold) == Set([other]) {
                    out.refusal = .margin
                    fillOneEditField(&out, folded: fw, winnerScore: out.winnerScore)
                    return out
                }
            }
        }
        // v0.74i (Corrector Lab entry #47): the four
        // ED stand-downs, applied to the JUDGED fire
        // only — the margin verdict, the S2 surcharge
        // and the V1 veto above have all passed, so
        // what stands here is a fire the field fully
        // judged; a stand-down silences it and can
        // never create one, so the valid-form sweeps
        // stay zero by construction. The guards read
        // the conditioned winner (best, post F-J).
        // The twin-path fire above keeps its own
        // arbitration (paradigm block + fit) — the
        // lab priced these guards on the margin
        // judge, and the twin domain's shapes do not
        // overlap them. Diary price: 8 Brian-judged
        // wrongs silenced, 0 rights lost.
        // (M1d) The typed fold is a generated verb
        // form the lists miss (sumaba, abordaba):
        // a plausible word, not a typo — silence.
        // (M2-6000) The typed fold is a strict prefix
        // of a rank<6000 list fold or of a My Words
        // word, and the winner does not start with
        // it (ulti, whose completion ultimo outranks
        // the field's multi): he is mid-word, not
        // mistyping — silence. Dropped-final-letter
        // typos survive: their winner IS the
        // completion, so it starts with the typed
        // fold.
        // (M4c) The typed fold ends in a >=3
        // same-letter run (shiii, Wokiiii): expressive
        // lengthening lives at word end — silence.
        // Medial triples (joggging) still fire.
        // (C-dsub-3.0) Capitalised typed surface, a
        // dictionary substitution winner costing
        // >= 3.0 (Quinua->Quinta, 4.0): a proper noun
        // the lists miss, not a typo — silence.
        // Neighbour substitutions cost 2.0 and stand
        // (Elememtary, Graciad); other kinds stand
        // (Costoco's EN-frame winner Costco is
        // insertion-kind, so the guard stands aside
        // and F-J fires it right); a seed/personal
        // winner (rank nil) stands.
        if out.standDown {
            out.refusal = .margin
            fillOneEditField(&out, folded: fw, winnerScore: out.winnerScore)
            return out
        }
        // v0.76i (LABLOG entry #49, Part C v2): the
        // winner-rank gate — the lock yields only
        // toward a very common word of the dominant
        // language (dom-rank <= 100, dom-assigned).
        // R_W300 was priced (R11/W0) but exposes
        // problem/moment; not shipped. v0.77i
        // (LABLOG entry #52): this stays the PLAIN
        // road's gate; lock-yield v3's fit road
        // (R_W300 behind DEEP40 fit) reads the
        // outcome in lockYieldFix.
        if lockYield {
            guard let dom else {
                out.refusal = .margin
                fillOneEditField(&out, folded: fw, winnerScore: out.winnerScore)
                return out
            }
            let rd = (dom == "es" ? pairRankES : pairRankEN)[bestFold] ?? Int.max
            let ro = (dom == "es" ? pairRankEN : pairRankES)[bestFold] ?? Int.max
            guard rd <= 100 && rd < ro else {
                out.refusal = .margin
                fillOneEditField(&out, folded: fw, winnerScore: out.winnerScore)
                return out
            }
        }
        var fixed = best.word
        // Keep his capitalisation.
        if let first = w.first, first.isUppercase {
            fixed = fixed.prefix(1).uppercased() + fixed.dropFirst()
        }
        out.fix = fixed
        out.refusal = .fixed
        out.channel = .ed
        return out
    }

    /// v0.77i (LABLOG entry #52): the #47
    /// stand-downs as one reusable reading of a
    /// (typed, winner) pair — the margin verdict's
    /// fire and every arbiter/lock-yield release
    /// face the same four guards (the lab's
    /// package_guard at capT 3.0).
    private func edStandDowns(typed w: String, folded fw: String,
                              winner: EDEntry, winnerFold: String) -> Bool {
        if BigramData.morphVerbFolds.contains(fw) { return true }
        if !winnerFold.hasPrefix(fw),
           prefixCompletions6k.contains(fw)
            || personal.contains(where: {
                let pf = fold($0)
                return pf.count > fw.count && pf.hasPrefix(fw)
            }) {
            return true
        }
        if let last = fw.last {
            var run = 0
            for ch in fw.reversed() {
                if ch != last { break }
                run += 1
            }
            if run >= 3 { return true }
        }
        if w.first?.isUppercase == true,
           w.dropFirst().first?.isLowercase == true,
           winner.kind == .substitution, winner.rank != nil,
           let cost = editCostOne(fw, winnerFold), cost >= 3.0 {
            return true
        }
        return false
    }

    /// The sentence's folded tokens before the
    /// just-completed word — edDominantLang's own
    /// window (reset at . ? !), as a list.
    private func sentenceFoldsBefore(_ w: String) -> [String] {
        var words: [String] = []
        for t in contextMarkedTokens(before: w) {
            if t == "." || t == "?" || t == "!" { words = [] }
            else if t != "¿" { words.append(t) }
        }
        return words
    }

    /// v0.77i (LABLOG entry #52): the three margin
    /// arbiters, tried in doctrine order on a
    /// margin-failed judgement. Returns the entry
    /// to fire, or nil. The caller applies the
    /// #47 stand-downs to the returned winner.
    private func edMarginArbiter(typed w: String, folded fw: String,
                                 judgement j: EDJudgement) -> EDEntry? {
        let winnerFold = fold(j.winner.word)
        let runnerFold = j.runnerUp.map { fold($0.word) }
        let prev = previousWord(before: w).map { fold($0) }
        // (1) The estar+gerund frame (mandndo): an
        // estar form immediately before, a gerund
        // winner, and a runner-up that shares its
        // stem (lcp >= 4) or none. Bench R67/W0;
        // participle probe 0/2,078.
        if let prev, BigramData.estarForms.contains(prev),
           winnerFold.hasSuffix("ando") || winnerFold.hasSuffix("iendo")
            || winnerFold.hasSuffix("yendo"),
           runnerFold == nil || sharedPrefixLength(winnerFold, runnerFold!) >= 4 {
            return j.winner
        }
        // (2) Gender-twin arbitration (obviis): the
        // top two are -o/-a (or -os/-as) twins of
        // one stem; the sentence's determiners
        // vote one gender unanimously and its
        // number words vote the twins' number;
        // the agreeing twin fires. An enclitic
        // stem (ar/er/ir infinitive) stays silent
        // — the "twin" is a verb+clitic shape.
        if let ru = j.runnerUp, let rf = runnerFold {
            let pluralPair = (winnerFold.hasSuffix("os") && rf.hasSuffix("as"))
                || (winnerFold.hasSuffix("as") && rf.hasSuffix("os"))
            let singularPair = (winnerFold.hasSuffix("o") && rf.hasSuffix("a"))
                || (winnerFold.hasSuffix("a") && rf.hasSuffix("o"))
            let stemW = pluralPair ? String(winnerFold.dropLast(2)) : String(winnerFold.dropLast())
            let stemR = pluralPair ? String(rf.dropLast(2)) : String(rf.dropLast())
            if (pluralPair || singularPair), stemW == stemR {
                let tokens = sentenceFoldsBefore(w)
                var genders = Set<String>()
                var nPl = 0, nSg = 0
                for t in tokens {
                    if let g = BigramData.detGender52[t] { genders.insert(g) }
                    if BigramData.twinPluralWords.contains(t) { nPl += 1 }
                    if BigramData.twinSingularWords.contains(t) { nSg += 1 }
                }
                let enclitic = (stemW.hasSuffix("ar") || stemW.hasSuffix("er")
                                || stemW.hasSuffix("ir")) && foldedESSet.contains(stemW)
                if genders.count == 1, nPl != nSg, (nPl > nSg) == pluralPair, !enclitic {
                    let g = genders.first!
                    let winnerGender = (winnerFold.hasSuffix("o") || winnerFold.hasSuffix("os")) ? "m" : "f"
                    return winnerGender == g ? j.winner : ru
                }
            }
        }
        // (3) ED fit-release R2 (oase): the DEEP40
        // pair count after the previous word
        // separates winner from runner-up 10x
        // (cw >= 10), the gap is within 3.5 of
        // the base requirement, and the winner's
        // surface bears no diacritic. Corpora
        // +152R/4W; diary guard 1 true wrong
        // (docx>doce, named residue).
        if let prev, j.gap >= j.neededBase - 3.5,
           fold(j.winner.word) == j.winner.word.lowercased() {
            let cw = BigramData.deep40Count(prev, winnerFold)
            let cr = runnerFold.map { BigramData.deep40Count(prev, $0) } ?? 0
            if cw >= 10 && Double(cw) >= 10.0 * Double(max(cr, 1)) {
                return j.winner
            }
        }
        return nil
    }

    /// v0.77i (LABLOG entry #53): ED2's one-edit
    /// competitor field — the lab's entries_for
    /// over the FULL pools (seeds 95, My Words
    /// 90, every one-edit list entry at its
    /// frequency score, admitted or not), reduced
    /// to its best score and its fold set. The
    /// shipped field's pools are narrower; the
    /// competitor gate was priced against the
    /// full field, so the full field is what
    /// ED2 must beat.
    private func fillOneEditField(_ out: inout EDOutcome, folded fw: String, winnerScore: Double) {
        guard fw.count >= 9 else { return }
        let letters: [Character] = Array("abcdefghijklmnopqrstuvwxyzñ")
        let chars = Array(fw)
        var variants = Set<String>()
        for i in chars.indices {
            variants.insert(String(chars[..<i]) + String(chars[(i + 1)...]))
            for l in letters where l != chars[i] {
                variants.insert(String(chars[..<i]) + String(l) + String(chars[(i + 1)...]))
            }
        }
        for i in 0...chars.count {
            for l in letters {
                variants.insert(String(chars[..<i]) + String(l) + String(chars[i...]))
            }
        }
        for i in 0..<(chars.count - 1) where chars[i] != chars[i + 1] {
            var c = chars
            c.swapAt(i, i + 1)
            variants.insert(String(c))
        }
        var best = -1000.0
        var folds = Set<String>()
        let personalFolds = Set(personal.map { fold($0) })
        for cf in variants where cf != fw {
            if cf.hasPrefix(fw) && cf.count > fw.count + 1 { continue }
            guard let cost = editCostOne(fw, cf) else { continue }
            var hit = false
            if foldedSeeds.contains(cf) { best = max(best, 95 - cost); hit = true }
            if personalFolds.contains(cf) { best = max(best, 90 - cost); hit = true }
            if let r = pairRankES[cf] {
                best = max(best, 40.0 * (1.0 - Double(r) / Double(WordLists.es.count)) - cost); hit = true
            }
            if let r = pairRankEN[cf] {
                best = max(best, 40.0 * (1.0 - Double(r) / Double(WordLists.en.count)) - cost); hit = true
            }
            if hit { folds.insert(cf) }
        }
        out.oneBest = max(best, winnerScore)
        out.oneFolds = folds
    }

    /// v0.77i (LABLOG entry #53): ED2 — the
    /// two-neighbour-substitution admission.
    /// Candidates sit at exactly two keyboard-
    /// neighbour substitutions on the typed
    /// letters (ñ its own key), over the full
    /// lists + seeds/My Words, excluding every
    /// fold the one-edit field already holds.
    /// The winner must clear 6.0 over its ED2
    /// runner-up and beat the best one-edit
    /// competitor by 4.0 (mandsrina's mandarina
    /// keeps it silent). Ranking reads the
    /// dominant language's score when the fold
    /// has an entry there, else the overall
    /// score taxed 6 — the lab priced the ES
    /// reading; the EN mirror is its symmetric
    /// twin. Corpus R583/W0.
    private func ed2Fix(for w: String, folded fw: String,
                        oneBest: Double, oneFolds: Set<String>) -> String? {
        guard fw.count >= 9 else { return nil }
        // fold, keeping ñ distinct (its own key).
        var baseChars: [Character] = []
        for ch in w.lowercased() {
            baseChars.append(ch == "ñ" ? "ñ" : Character(fold(String(ch))))
        }
        func neighbourSubs(_ s: [Character]) -> [[Character]] {
            var out: [[Character]] = []
            for i in s.indices {
                for nb in keyNeighbours[s[i]] ?? [] where nb != s[i] {
                    var c = s
                    c[i] = nb
                    out.append(c)
                }
            }
            return out
        }
        var bestCost: [String: Double] = [:]
        let personalFolds = Set(personal.map { fold($0) })
        for mid in neighbourSubs(baseChars) {
            guard let c1 = editCostOne(String(baseChars), String(mid)) else { continue }
            for fin in neighbourSubs(mid) where fin != baseChars {
                let finFold = fold(String(fin))
                guard foldedESSet.contains(finFold) || foldedENSet.contains(finFold)
                        || foldedSeeds.contains(finFold)
                        || personalFolds.contains(finFold)
                else { continue }
                guard let c2 = editCostOne(String(mid), String(fin)) else { continue }
                let tot = c1 + c2
                if tot < (bestCost[finFold] ?? .infinity) { bestCost[finFold] = tot }
            }
        }
        let dom = lang == "bi" ? edDominantLang(before: w) : lang
        var ranked: [(fold: String, surface: String, score: Double)] = []
        for (cf, cost) in bestCost where !oneFolds.contains(cf) {
            var score = -1000.0
            var surfBest = cf
            var scoreDom: Double? = nil
            var surfDom: String? = nil
            if let r = pairRankES[cf] {
                let sc = 40.0 * (1.0 - Double(r) / Double(WordLists.es.count)) - cost
                if sc > score { score = sc; surfBest = WordLists.es[r] }
                if dom == "es" { scoreDom = sc; surfDom = WordLists.es[r] }
            }
            if let r = pairRankEN[cf] {
                let sc = 40.0 * (1.0 - Double(r) / Double(WordLists.en.count)) - cost
                if sc > score { score = sc; surfBest = WordLists.en[r] }
                if dom == "en" { scoreDom = sc; surfDom = WordLists.en[r] }
            }
            if foldedSeeds.contains(cf) || personalFolds.contains(cf) {
                let sc = (foldedSeeds.contains(cf) ? 95.0 : 90.0) - cost
                let surf = seedWords.first(where: { fold($0) == cf })
                    ?? personal.first(where: { fold($0) == cf }) ?? cf
                if sc > score { score = sc; surfBest = surf }
                if scoreDom == nil || sc > scoreDom! { scoreDom = sc; surfDom = surf }
            }
            guard score > -1000 else { continue }
            if let sd = scoreDom, let sf = surfDom {
                ranked.append((cf, sf, sd))
            } else {
                ranked.append((cf, surfBest, score - 6.0))
            }
        }
        ranked.sort { $0.score > $1.score }
        guard let win = ranked.first else { return nil }
        let ruScore = ranked.count > 1 ? ranked[1].score : -1000.0
        guard win.score - ruScore >= 6.0, win.score >= 0.0,
              win.score >= oneBest + 4.0 else { return nil }
        var fixed = win.surface
        if let first = w.first, first.isUppercase {
            fixed = fixed.prefix(1).uppercased() + fixed.dropFirst()
        }
        return fixed
    }

    /// v0.79i (LABLOG entry #55): ED2x — two edits of
    /// MIXED kinds {sub+transp, transp+ins, sub+ins}
    /// (both orders; drop pairs priced as poison and
    /// excluded), len >= 9, the same refusal seat and
    /// competitor discipline as ED2: the winner beats
    /// the ED2x runner-up by >= 8 and the best
    /// one-edit competitor by >= 4. Gerund-shape
    /// guard: a typed -ando/-iendo/-endo whose stem
    /// derives a verb (or ends in a vowel) is a verb
    /// form, never a typo (peloteando, nicagando).
    /// Price: R374/W2 p.9947; diary guard 0 fires.
    private func ed2xFix(for w: String, folded fw: String,
                         oneBest: Double, oneFolds: Set<String>) -> String? {
        guard fw.count >= 9 else { return nil }
        for suf in ["ando", "iendo", "endo"] where fw.hasSuffix(suf) && fw.count > suf.count + 2 {
            let stem = String(fw.dropLast(suf.count))
            let verbStem = ["ar", "er", "ir"].contains(
                where: { foldedESSet.contains(stem + $0) || foldedENSet.contains(stem + $0) })
            if verbStem || stem.hasSuffix("cag")
                || (stem.last.map { "aeiou".contains($0) } ?? false) {
                return nil
            }
        }
        var baseChars: [Character] = []
        for ch in w.lowercased() {
            baseChars.append(ch == "ñ" ? "ñ" : Character(fold(String(ch))))
        }
        // One edit of one kind: (result, kind, cost).
        func edits1(_ s: [Character]) -> [([Character], String, Double)] {
            var out: [([Character], String, Double)] = []
            let sStr = String(s)
            for i in s.indices {
                for nb in keyNeighbours[s[i]] ?? [] where nb != s[i] {
                    var c = s
                    c[i] = nb
                    if let cost = editCostOne(sStr, String(c)) {
                        out.append((c, "sub", cost))
                    }
                }
            }
            for i in 0..<(s.count - 1) where s[i] != s[i + 1] {
                var c = s
                c.swapAt(i, i + 1)
                out.append((c, "transp", 5.6))
            }
            for i in 0...s.count {
                for c in "abcdefghijklmnñopqrstuvwxyz" {
                    var t = s
                    t.insert(c, at: i)
                    out.append((t, "ins", 7.2))
                }
            }
            return out
        }
        let shipKinds: Set<String> = ["sub+transp", "transp+sub",
                                      "transp+ins", "ins+transp",
                                      "sub+ins", "ins+sub"]
        var bestCost: [String: Double] = [:]
        let personalFolds = Set(personal.map { fold($0) })
        for (mid, k1, c1) in edits1(baseChars) {
            for (fin, k2, c2) in edits1(mid) where k2 != k1 && fin != baseChars {
                guard shipKinds.contains(k1 + "+" + k2) else { continue }
                let finFold = fold(String(fin))
                guard foldedESSet.contains(finFold) || foldedENSet.contains(finFold)
                        || foldedSeeds.contains(finFold)
                        || personalFolds.contains(finFold)
                else { continue }
                let tot = c1 + c2
                if tot < (bestCost[finFold] ?? .infinity) { bestCost[finFold] = tot }
            }
        }
        let dom = lang == "bi" ? edDominantLang(before: w) : lang
        var ranked: [(fold: String, surface: String, score: Double)] = []
        for (cf, cost) in bestCost where !oneFolds.contains(cf) {
            var score = -1000.0
            var surfBest = cf
            var scoreDom: Double? = nil
            var surfDom: String? = nil
            if let r = pairRankES[cf] {
                let sc = 40.0 * (1.0 - Double(r) / Double(WordLists.es.count)) - cost
                if sc > score { score = sc; surfBest = WordLists.es[r] }
                if dom == "es" { scoreDom = sc; surfDom = WordLists.es[r] }
            }
            if let r = pairRankEN[cf] {
                let sc = 40.0 * (1.0 - Double(r) / Double(WordLists.en.count)) - cost
                if sc > score { score = sc; surfBest = WordLists.en[r] }
                if dom == "en" { scoreDom = sc; surfDom = WordLists.en[r] }
            }
            if foldedSeeds.contains(cf) || personalFolds.contains(cf) {
                let sc = (foldedSeeds.contains(cf) ? 95.0 : 90.0) - cost
                let surf = seedWords.first(where: { fold($0) == cf })
                    ?? personal.first(where: { fold($0) == cf }) ?? cf
                if sc > score { score = sc; surfBest = surf }
                if scoreDom == nil || sc > scoreDom! { scoreDom = sc; surfDom = surf }
            }
            guard score > -1000 else { continue }
            if let sd = scoreDom, let sf = surfDom {
                ranked.append((cf, sf, sd))
            } else {
                ranked.append((cf, surfBest, score - 6.0))
            }
        }
        ranked.sort { $0.score > $1.score }
        guard let win = ranked.first else { return nil }
        let ruScore = ranked.count > 1 ? ranked[1].score : -1000.0
        guard win.score - ruScore >= 8.0,
              win.score >= oneBest + 4.0 else { return nil }
        var fixed = win.surface
        if let first = w.first, first.isUppercase {
            fixed = fixed.prefix(1).uppercased() + fixed.dropFirst()
        }
        return fixed
    }

    private func autoFix(for w: String) -> String? { autoFixDetailed(for: w).fix }

    /// v0.53i: the length of the longest common prefix of
    /// two folded forms — the lab's stem test for the
    /// same-stem margin rule in autoFixDetailed (entry
    /// #18: folded forms sharing a prefix of 4+ letters
    /// count as forms of the same verb family).
    private func sharedPrefixLength(_ a: String, _ b: String) -> Int {
        var n = 0
        for (x, y) in zip(a, b) {
            guard x == y else { break }
            n += 1
        }
        return n
    }

    /// v0.66i: true when b is a with exactly one adjacent
    /// pair of letters swapped — the transposition shape
    /// editCostOne prices at 5.6, and the shape whose
    /// winners clear the 4.0 margin in autoFixDetailed
    /// (LABLOG entry #34). Same test editCostOne runs:
    /// equal length, exactly two differing positions,
    /// adjacent, and each holding the other's letter.
    private func isTransposition(_ a: String, _ b: String) -> Bool {
        let x = Array(a), y = Array(b)
        guard x.count == y.count else { return false }
        var diffs: [Int] = []
        for i in x.indices where x[i] != y[i] { diffs.append(i) }
        guard diffs.count == 2 else { return false }
        let i = diffs[0], j = diffs[1]
        return j == i + 1 && x[i] == y[j] && x[j] == y[i]
    }

    /// v0.57i: is this scored entry a TWIN-PATH candidate
    /// (the lab's _twin_path, experiments22)? A DICTIONARY
    /// entry — seeds, My Words and learned words carry no
    /// rank and are never twin-path — whose candidate is
    /// an OMISSION (its fold is the typed fold plus one
    /// letter: every letter he typed survives, in order)
    /// and whose surface is its fold's ONLY dictionary
    /// realization, a realization that bears a diacritic:
    /// the word is reachable only through its fold
    /// (sugirió through sugirio). sufrió is a plain
    /// rival: a substitution, and his g must be discarded
    /// for an f.
    private func twinPathEntry(_ e: (word: String, score: Double, dict: Bool),
                               typedFold fw: String) -> Bool {
        guard e.dict else { return false }
        let cf = fold(e.word)
        guard cf.count == fw.count + 1 else { return false }
        guard let sibs = foldedSiblings[cf], sibs == [e.word] else { return false }
        return e.word.lowercased() != cf
    }

    /// v0.57i: arbiter (a) of the twin-path rule — the
    /// paradigm block (experiments23's lemma_block): the
    /// typed word is one edit from the twin target's own
    /// LEMMA (infinitive), so he meant the infinitive,
    /// not a conjugated twin (hablra is one edit from
    /// hablar; estra from estar; volvré from volver). A
    /// twin target with no paradigm entry cannot be
    /// blocked, exactly as the lab's acceptance ran.
    private func twinLemmaBlocked(typedFold fw: String, twinFold: String) -> Bool {
        for lemmaFold in BigramData.lemmaFolds(ofForm: twinFold) {
            if editCostOne(fw, lemmaFold) != nil { return true }
        }
        return false
    }

    /// v0.57i: arbiter (b) of the twin-path rule — the
    /// bigram fit at R3 (experiments23's fit_confirm):
    /// the twin's pair count after the previous word
    /// beats the plain rival's by 3x (an unattested rival
    /// counts as 1); both-zero never confirms, and with
    /// no previous word there is nothing to judge. The
    /// counts are the merged lookup every shipped gate
    /// reads (BigramData's seed MAX — now including the
    /// twin-domain seed — plus his learned counts), which
    /// is what makes the flagship's 9/0 after "me" true
    /// on the phone and not only in the lab.
    private func twinFitConfirmed(typed w: String, twinFold: String,
                                  plainFold: String) -> Bool {
        guard let prev = previousWord(before: w) else { return false }
        let pf = fold(prev)
        let ct = bigramPairCount(pf, twinFold)
        let cp = bigramPairCount(pf, plainFold)
        if ct == 0 && cp == 0 { return false }
        return ct >= 3 * max(cp, 1)
    }

    /// v0.56i (Corrector Lab Phase 6, LABLOG entry #23):
    /// the HAND LIST of folded forms that are not words,
    /// however the frequency lists spell them — today
    /// exactly one: "ek", a noise entry in BOTH lists
    /// (ES rank 44,752 / EN rank 34,720) that the
    /// dictionary guard was mistaking for a real word.
    /// This is the tilde patch's shape — named forms
    /// only, never a rank rule — and ONLY the short-word
    /// stage below reads it: a listed form may enter
    /// that stage's candidate field despite appearing in
    /// the dictionary sets, and there it alone gets the
    /// photo-finish branch. The main fixer, the pair
    /// stage, the patterns, pair memory and the
    /// suggestion bar never see this list. Any future
    /// form enters by this same list and gets the same
    /// measured rule (entry #23: the scoped package's
    /// measured cost was exactly zero everywhere, and
    /// ek -> el fires in Brian's real frame).
    /// v0.71i (LABLOG entry #41): "qur" admitted by the
    /// same five tests — in the EN list (rank 28,651)
    /// with no authority entry, zero corpus attestation,
    /// and a mirror that fires que under the v2c release
    /// below (its 1.31 margin never reaches the
    /// photo-finish branch; the release zone carries it).
    private let nonWordForms: Set<String> = ["ek", "qur"]

    /// v0.52i (Corrector Lab Phase 4, LABLOG entries #15
    /// and #20): fixes for SHORT words — 2-3 letters that
    /// are not words at all. The main fixer above refuses
    /// everything under 4 letters (its length guard keeps
    /// real short words safe), which also locked out
    /// every short TYPO. Entry #15's standalone path could
    /// not separate its fires (21 right / 16 wrong); entry
    /// #20 found the separator: CONTEXT. The adopted
    /// configuration, ported as measured:
    ///   - the typed form must be invalid EVERYWHERE:
    ///     neither dictionary, not a seed, not one of his
    ///     words, not a word he has completed twice, not
    ///     on his never-correct list (valid short words —
    ///     sol, mar, red — never reach the candidate stage
    ///     at all; the lab counted 0 violations on all
    ///     4,212 valid 2-3 letter forms);
    ///   - candidates are the one-edit neighbours in the
    ///     top 2000 of each list (his seeds and My Words
    ///     at their usual bases, as the lab's stage
    ///     considers them), priced with editCostOne, and
    ///     the winner must clear the margin (4.0 since
    ///     v0.54i, behind the language gate below) over
    ///     the runner-up;
    ///   - AND the winner must be confirmed by the
    ///     sentence: its bigram count after the previous
    ///     word (the same seed + learned count the pair
    ///     stage's context term uses) must beat the
    ///     runner-up's by 10x — an unattested rival counts
    ///     as 1, so a lone winner needs at least 10
    ///     attestations, and when NEITHER side is attested
    ///     the path stays silent.
    /// v0.54i (Phase 6, LABLOG entry #21) adds the
    /// SENTENCE-LANGUAGE GATE before the rivalry is
    /// judged: the sentence's dominant language is voted
    /// by the split guard's own rank vote
    /// (pairDominantLang), and a DICTIONARY candidate
    /// assigned solely to the OTHER language leaves the
    /// field — his seeds and My Words are never filtered.
    /// Belonging is the split guard's test (rank <= 3000
    /// in one list and better than in the other; equal
    /// ranks mean both), with four assignments fixed by
    /// the authorities (RAE/Oxford/Cambridge, SOURCES.md):
    /// she is English only, que is Spanish only, he and
    /// a live in both. A candidate assigned to neither
    /// list (the ek class: noise in both) is never
    /// filtered. Behind the gate the margin is 4.0, not
    /// 6.0 — the two changes are one configuration,
    /// measured together: short bench 35 right / 1 wrong,
    /// zero violations on the valid forms. That is what
    /// finally separates "qhe": in a Spanish sentence
    /// "she" (37.16) is not in the field at all, so
    /// "que" (37.17) faces "he" — a form of both
    /// languages, never filtered — and clears it by
    /// 4.38. v0.56i (Phase 6, entry #23) adds the ek
    /// package, scoped to the hand list above: a listed
    /// form skips the dictionary-set guard (the stage's
    /// other guards — never-correct, seeds, My Words,
    /// completed-twice, all-caps — still apply in full),
    /// and when its post-gate top-two gap is a true
    /// photo-finish (< 1.0) the margin is not judged at
    /// all: the bigram ratio decides instead, at R50 —
    /// the seat (leader or runner-up) with the higher
    /// pair count after the previous word fires iff its
    /// count beats the rival's by 50x (an unattested
    /// rival counts as 1; both-zero and no-previous-word
    /// stay silent). The general photo-finish rule was
    /// REJECTED at every ratio (its wrongs rise under
    /// both framings); behind the hand-list door its
    /// measured cost was exactly zero on the bench, the
    /// valid forms, both corpora, the cases and the
    /// guards. Every unlisted form sees the shipped
    /// stage unchanged. All-caps short forms are refused, as
    /// everywhere else in this keyboard (acronyms are
    /// intentions, not typos) — a suppress-only guard the
    /// lab's lowercase bench never exercised.
    /// Which language a short-stage DICTIONARY candidate
    /// belongs to, for the v0.54i gate: the lab's
    /// cand_lang (experiments21). The authority overrides
    /// first — she has no RAE entry at all and is the
    /// English pronoun in Oxford/Cambridge; que is the
    /// Spanish conjunction/relative; he is a real form in
    /// BOTH (haber, DLE conjugation table; the English
    /// pronoun); a is the Spanish preposition and the
    /// English article. Otherwise the split guard's own
    /// belonging test over the per-language ranks: rank
    /// <= 3000 in one list and strictly better than in
    /// the other assigns that language; equal ranks at
    /// <= 3000 assign both; anything else is unassigned
    /// (the ek class) and is never filtered.
    private func shortCandLang(_ cf: String) -> Set<String> {
        switch cf {
        case "she": return ["en"]
        case "que": return ["es"]
        case "he", "a": return ["es", "en"]
        default: break
        }
        let rES = pairRankES[cf] ?? Int.max
        let rEN = pairRankEN[cf] ?? Int.max
        if rES == rEN { return rES <= 3000 ? ["es", "en"] : [] }
        if rES < rEN { return rES <= 3000 ? ["es"] : [] }
        return rEN <= 3000 ? ["en"] : []
    }

    private func shortWordFix(for w: String, folded fw: String) -> String? {
        guard w.count >= 2, w.count <= 3 else { return nil }
        if w == w.uppercased(), w != w.lowercased() { return nil }
        guard !noCorrect.contains(fw) else { return nil }
        // v0.56i: a hand-listed non-word (nonWordForms)
        // is NOT valid, however the lists spell it — it
        // alone skips the dictionary-set guard. Every
        // other guard in this stage still applies to it.
        let handListed = nonWordForms.contains(fw)
        // v0.77i (LABLOG entry #52): the deep-
        // validity yield — 1,328 len<=3 folds the
        // lists carry only as deep noise (min
        // rank >= 50,000, attestation <= 10: qye,
        // qie, kos, dw) skip the validity guard
        // like the hand list, and the shipped
        // stage judges them. The photo-finish
        // branch stays the hand list's alone.
        let deepYield = BigramData.deepYieldFolds.contains(fw)
        if !handListed && !deepYield {
            guard !foldedESSet.contains(fw), !foldedENSet.contains(fw) else { return nil }
        }
        guard !foldedSeeds.contains(fw) else { return nil }
        guard !personal.contains(where: { fold($0) == fw }) else { return nil }
        for (surface, count) in learned where count >= 2 && fold(surface) == fw { return nil }
        var scored: [(word: String, score: Double, dict: Bool)] = []
        func consider(_ surface: String, _ base: Double, dict: Bool) {
            let cf = fold(surface)
            guard cf != fw, !(cf.hasPrefix(fw) && cf.count > fw.count + 1),
                  let cost = editCostOne(fw, cf) else { return }
            scored.append((surface, base - cost, dict))
        }
        for seed in seedWords { consider(seed, 95, dict: false) }
        for p in personal { consider(p, 90, dict: false) }
        let lists: [[String]] = lang == "en" ? [WordLists.en]
            : lang == "bi" ? [WordLists.es, WordLists.en]
            : [WordLists.es]
        for list in lists {
            for (rank, word) in list.prefix(2000).enumerated() {
                consider(word, 40.0 * (1.0 - Double(rank) / Double(list.count)), dict: true)
            }
        }
        // v0.54i: the sentence-language gate, applied to
        // the candidate field BEFORE the rivalry is
        // judged. The previous word is read from the
        // document exactly as the pair stage reads it; it
        // also votes alone when the sentence offers
        // nothing (pairDominantLang's own fallback). No
        // decided language -> nothing is filtered. Only
        // dictionary candidates can leave; a candidate
        // assigned to both languages, or to neither, is
        // never filtered.
        let prev = previousWord(before: w)
        if let dom = pairDominantLang(before: w, prev: prev) {
            scored = scored.filter { e in
                guard e.dict else { return true }
                let langs = shortCandLang(fold(e.word))
                return langs.count != 1 || langs.contains(dom)
            }
        }
        guard let best = scored.max(by: { $0.score < $1.score }) else { return nil }
        let bestFold = fold(best.word)
        let rivals = scored.filter { fold($0.word) != bestFold }
        let runnerUp = rivals.map { $0.score }.max() ?? -1000
        // v0.56i: the photo-finish branch, active ONLY
        // for a hand-listed typed form (today: ek). When
        // its post-gate top-two gap is < 1.0 the margin
        // is not judged; the bigram ratio at R50 decides
        // instead — the seat with the higher pair count
        // after the previous word fires iff its count
        // beats the rival's by 50x (an unattested rival
        // counts as 1, both-zero stays silent, and with
        // no previous word there is nothing to judge).
        // For ek the seats coincide: el leads ei on
        // score (the 0.67 gap that locked it out) and on
        // count after "con" (30,349 vs 381 in the full
        // table; on device the rival reads 0, which only
        // widens the ratio). Unlisted forms never enter
        // this branch and see the shipped stage below,
        // byte for byte.
        if handListed, best.score - runnerUp < 1.0,
           let prev = prev,
           let runnerWord = rivals.filter({ $0.score == runnerUp })
                                  .map({ $0.word }).max() {
            let pf = fold(prev)
            let cw = bigramPairCount(pf, bestFold)
            let cr = bigramPairCount(pf, fold(runnerWord))
            if cw != 0 || cr != 0 {
                let fitIsBest = cw >= cr
                let fitCount = fitIsBest ? cw : cr
                let rivalCount = fitIsBest ? cr : cw
                if Double(fitCount) >= 50.0 * Double(max(rivalCount, 1)) {
                    var fixed = fitIsBest ? best.word : runnerWord
                    // Keep his capitalisation.
                    if let first = w.first, first.isUppercase {
                        fixed = fixed.prefix(1).uppercased() + fixed.dropFirst()
                    }
                    return fixed
                }
            }
            return nil
        }
        // v0.68i (LABLOG #36): the append margin. When
        // the winner's fold is exactly the typed fold
        // plus one trailing letter (an end-omission
        // winner — "obr" -> obra), the required margin
        // is 3.0, not the stage's 4.0: the sweep found
        // the yield saturates at 3.0 (obr -> obra,
        // ugl -> ugly), the [2.0, 3.0) band is empty on
        // every instrument, and every point was clean
        // (zero bench deltas, zero violations on all
        // 8,247 valid forms). A winner released by the
        // lower margin still faces the R10 ratio gate
        // and the both-zero rule below. The ek
        // photo-finish branch above never reads this
        // threshold (it is entered on the raw gap
        // before the margin check) and is untouched.
        let requiredMargin = (bestFold.count == fw.count + 1 && bestFold.hasPrefix(fw)) ? 3.0 : 4.0
        // v0.69i (LABLOG entries #37-#38): the sister
        // arbitration, in its SCOPED reading. When the top
        // two folds are BOTH exactly the typed fold plus
        // one trailing letter (the sister shape — otr ->
        // otra/otro, dij -> dijo/dije, tuv -> tuvo/tuve),
        // the score gap is a photo-finish by construction
        // (every measured sister gap is < 1.0) and the
        // margin verdict below can only refuse; where it
        // would, the previous word's bigram counts judge
        // instead: the higher-count seat fires iff
        // hi >= 10 * max(lo, 1) — the R10 bar this stage
        // already trusts — and no previous word, or both
        // counts zero, refuses. The counts read the same
        // source the R10 gate below reads, which since
        // this version includes the sister-domain seed
        // (BigramData, entry #38): under the merged
        // source the lab's natural bench reproduces its
        // full-table ledger digit for digit (95R/2W/155
        // silent), because frames like (no, dijo) = 518
        // vs (no, dije) = 782 finally attest BOTH sisters
        // on device. The arbitration replaces the verdict
        // inside its scope only: a sister field the margin
        // already passes never reaches it, and outside
        // the sister shape nothing in this stage moves.
        if best.score - runnerUp < requiredMargin,
           let sisterWord = rivals.filter({ $0.score == runnerUp })
                                  .map({ $0.word }).max() {
            let sisterFold = fold(sisterWord)
            if bestFold.count == fw.count + 1, bestFold.hasPrefix(fw),
               sisterFold.count == fw.count + 1, sisterFold.hasPrefix(fw) {
                guard let prev = prev else { return nil }
                let pf = fold(prev)
                let cw = bigramPairCount(pf, bestFold)
                let cr = bigramPairCount(pf, sisterFold)
                if cw == 0 && cr == 0 { return nil }
                let bestIsFit = cw >= cr
                let hi = bestIsFit ? cw : cr
                let lo = bestIsFit ? cr : cw
                guard Double(hi) >= 10.0 * Double(max(lo, 1)) else { return nil }
                var fixed = bestIsFit ? best.word : sisterWord
                // Keep his capitalisation.
                if let first = w.first, first.isUppercase {
                    fixed = fixed.prefix(1).uppercased() + fixed.dropFirst()
                }
                return fixed
            }
        }
        // v0.71i (LABLOG entry #41): the v2c release, in
        // the margin-failed zone the sister arbitration
        // above leaves behind. When the score gap cannot
        // separate the field but the previous word's
        // counts attest the winner at 10x the runner-up,
        // the winner fires — release-only: counts may
        // free the score winner, never crown the rival
        // (the either-seat reading, v2a, was rejected on
        // coherence: 876 shapes would change their
        // TARGET with the previous word; v2c holds target
        // flips at 2). Both-zero refuses by the same
        // arithmetic (0 >= 10 is false). This is the zone
        // that carries qur (margin 1.31; (que,que)=1204
        // against (que,sur)=0). Bench: ES 62R/3W,
        // adversarial 49R/56W, traps 0, zero violations
        // on all 8,247 valid forms.
        if best.score - runnerUp < requiredMargin {
            if let prev = prev, !rivals.isEmpty,
               let runnerWord = rivals.filter({ $0.score == runnerUp })
                                      .map({ $0.word }).max() {
                let pf = fold(prev)
                let cw = bigramPairCount(pf, bestFold)
                let cr = bigramPairCount(pf, fold(runnerWord))
                if Double(cw) >= 10.0 * Double(max(cr, 1)) {
                    var fixed = best.word
                    // Keep his capitalisation.
                    if let first = w.first, first.isUppercase {
                        fixed = fixed.prefix(1).uppercased() + fixed.dropFirst()
                    }
                    return fixed
                }
            }
            return nil
        }
        // The context gate: the previous word, read from
        // the document exactly as the pair stage reads it.
        guard let prev = prev else { return nil }
        // v0.70i (Corrector Lab Phase 9, LABLOG entry
        // #40 Part B): the unique-field waiver (v1b).
        // Brian's S127 "qud" fired after "el" but stayed
        // after "mayúscula": the field held ONE candidate
        // (que, margin 1038 against the floor), yet the
        // both-zero rule refused it because the pair
        // (mayuscula, que) is unattested — pair silence
        // treated as evidence against a winner with no
        // rival to separate. When the post-gate field is
        // unique (no rival fold survives) and a previous
        // word exists, the both-zero rule and the R10
        // ratio are waived and the winner fires;
        // sentence-initial stays silent (the no-prev
        // bypass was priced and rejected: +13W/+12W on
        // the benches). Measured: right 1384.4 / wrong
        // 444.5 (3.11:1) of unique-field mass the gate
        // was vetoing, zero movement on every standing
        // bench, zero violations on all 8.247 valid
        // forms (the waiver only touches forms that
        // already passed the validity gate).
        if rivals.isEmpty {
            var fixed = best.word
            // Keep his capitalisation.
            if let first = w.first, first.isUppercase {
                fixed = fixed.prefix(1).uppercased() + fixed.dropFirst()
            }
            return fixed
        }
        let pf = fold(prev)
        let cw = bigramPairCount(pf, bestFold)
        // The runner-up's identity, the lab's way: among
        // the rivals tied at the runner-up score, the
        // surface its max() names.
        let runnerWord = rivals.filter { $0.score == runnerUp }.map { $0.word }.max()
        let cr = runnerWord.map { bigramPairCount(pf, fold($0)) } ?? 0
        // v0.71i (LABLOG entry #41): the v1r20
        // winner-rank waiver. Brian's S141 "qhe" fired
        // after "Tiene" but stayed after "viendo": the
        // field, gate and margin (4.38) were identical —
        // the verdict flipped on seed thinness (the
        // shipped seed never saw (viendo, que); the full
        // table holds 41). When the margin verdict has
        // passed, the runner-up's fit is zero, and the
        // winner is a top-20 word in either list (a
        // function-word winner — que, not haz), the
        // both-zero/ratio refusal is waived: pair silence
        // about a function word is not evidence against
        // it. Measured R22.0/W0.4 (55:1), zeropair 0
        // forms, standing benches identical to v1b,
        // sweeps still zero — qhe now fires in both of
        // Brian's frames.
        if Double(cw) < 10.0 * Double(max(cr, 1)) {
            guard cr == 0, let r = pairRank[bestFold], r <= 20 else { return nil }
        }
        var fixed = best.word
        // Keep his capitalisation.
        if let first = w.first, first.isUppercase {
            fixed = fixed.prefix(1).uppercased() + fixed.dropFirst()
        }
        return fixed
    }

    // MARK: - v0.47i: pair memory (Corrector Lab, Phase 3)
    //
    // Brian's proposal (2026-12-05): the corrector should
    // learn from the corrections he makes by TAPPING a
    // suggestion. A (typed -> chosen) pair he taps twice
    // stops being a coincidence: the target is pinned to
    // the front of the bar from the first tap (boost, the
    // last step of computeSuggestions), and at count >= 2
    // it FIRES on its own — but only where the shipped
    // judge already agreed the word was an unexplained
    // typo and merely declined to guess (a candidate-stage
    // refusal). His history may override a margin, never
    // a guard: the fire re-checks validity in full, and a
    // word in My Words is never changed (Principle #1).
    // Undoing a memory fire erases and BANS the pairing
    // (bk_pairban_v1) without touching noCorrect — he
    // rejected this pairing, not the word. Design:
    // corrector-lab/pair_memory_design.md; simulation:
    // pair_memory_sim.py (21/21).
    private let pairFireK = 2
    private let pairMaxPairs = 300
    private let pairMaxPerTyped = 3
    private let pairMaxBan = 500

    private func pairKey(typedFold fw: String, chosenFold fc: String) -> String {
        fw + "\u{1}" + fc
    }

    private func savePairCounts() {
        let countsSnap = pairCounts, seenSnap = pairSeen
        let store = wordStore, ck = pairCountsKey, sk = pairSeenKey
        storeQueue.async {
            store.set(countsSnap, forKey: ck)
            store.set(seenSnap, forKey: sk)
        }
    }

    private func savePairBan() {
        let banSnap = pairBan
        let store = wordStore, bk = pairBanKey
        storeQueue.async { store.set(banSnap, forKey: bk) }
    }

    private var pairTotalPairs: Int {
        pairCounts.values.reduce(0) { $0 + $1.count }
    }

    /// Design §1.2: the surface the store records for a
    /// tapped chip — a My Words surface with the same fold
    /// wins (its surface is law), else the dictionary
    /// surface with the same fold whose lowercase form is
    /// the tapped form lowercased, else the tapped surface
    /// verbatim. Chips wear the typed case (a sentence
    /// start hands us "Cuando" for "cuando"); the store
    /// keeps the canonical surface, so the fire never has
    /// to guess what case the target really wears.
    private func pairCanonicalSurface(_ chosen: String) -> String {
        let fc = fold(chosen)
        if let p = personal.first(where: { fold($0) == fc }) { return p }
        if let sibs = foldedSiblings[fc],
           let s = sibs.first(where: { $0.lowercased() == chosen.lowercased() }) {
            return s
        }
        return chosen
    }

    /// The memorised target for a folded typed form:
    /// highest count wins, ties break by the most recent
    /// tap. Banned pairings are invisible here.
    private func pairBest(forFold fw: String) -> (surface: String, count: Int)? {
        guard let bucket = pairCounts[fw] else { return nil }
        let live = bucket.filter {
            !pairBan.contains(pairKey(typedFold: fw, chosenFold: fold($0.key)))
        }
        guard !live.isEmpty else { return nil }
        let best = live.max { a, b in
            if a.value != b.value { return a.value < b.value }
            let sa = pairSeen[pairKey(typedFold: fw, chosenFold: fold(a.key))] ?? 0
            let sb = pairSeen[pairKey(typedFold: fw, chosenFold: fold(b.key))] ?? 0
            return sa < sb
        }!
        return (best.key, best.value)
    }

    /// Design §2.3: weakest first — lowest count, then
    /// oldest last-used. A pair at count >= K is armed
    /// (load-bearing) and is evicted only when every
    /// stored pair is armed.
    private func pairEvictionLess(_ a: (armed: Bool, count: Int, seen: Double),
                                  _ b: (armed: Bool, count: Int, seen: Double)) -> Bool {
        if a.armed != b.armed { return !a.armed }
        if a.count != b.count { return a.count < b.count }
        return a.seen < b.seen
    }

    private func evictWeakestPair(inBucket fw: String) {
        guard let bucket = pairCounts[fw], !bucket.isEmpty else { return }
        var victim: (surface: String, order: (armed: Bool, count: Int, seen: Double))? = nil
        for (surface, count) in bucket {
            let order = (armed: count >= pairFireK, count: count,
                         seen: pairSeen[pairKey(typedFold: fw, chosenFold: fold(surface))] ?? 0)
            if let v = victim, !pairEvictionLess(order, v.order) { continue }
            victim = (surface, order)
        }
        guard let v = victim else { return }
        var b = bucket
        b.removeValue(forKey: v.surface)
        if b.isEmpty { pairCounts.removeValue(forKey: fw) } else { pairCounts[fw] = b }
        pairSeen.removeValue(forKey: pairKey(typedFold: fw, chosenFold: fold(v.surface)))
    }

    private func evictWeakestPairGlobal() {
        var victim: (fw: String, surface: String,
                     order: (armed: Bool, count: Int, seen: Double))? = nil
        for (fw, bucket) in pairCounts {
            for (surface, count) in bucket {
                let order = (armed: count >= pairFireK, count: count,
                             seen: pairSeen[pairKey(typedFold: fw, chosenFold: fold(surface))] ?? 0)
                if let v = victim, !pairEvictionLess(order, v.order) { continue }
                victim = (fw, surface, order)
            }
        }
        guard let v = victim else { return }
        var bucket = pairCounts[v.fw]!
        bucket.removeValue(forKey: v.surface)
        if bucket.isEmpty { pairCounts.removeValue(forKey: v.fw) }
        else { pairCounts[v.fw] = bucket }
        pairSeen.removeValue(forKey: pairKey(typedFold: v.fw, chosenFold: fold(v.surface)))
    }

    /// Design §1: the counting point. Called from
    /// chipTapped's generic branch ONLY (the emoji slot,
    /// emoji search and undo branches all return
    /// before it), before the typed form is deleted.
    /// Fold-equal taps (accent choices — the tilde
    /// system's jurisdiction — and the tap-to-save chip),
    /// pure completions and sub-3-letter typed forms
    /// never count; a banned pairing is dropped on the
    /// floor, so no invisible state rebuilds. Counting is
    /// NOT gated by the Corrector switch: the counts are
    /// behaviour data, like the bigram counts.
    private func notePairTap(typed: String, chosen: String) {
        guard typed.count >= 3 else { return }
        let fw = fold(typed)
        let rawFold = fold(chosen)
        guard rawFold != fw else { return }
        guard !rawFold.hasPrefix(fw) else { return }
        let surface = pairCanonicalSurface(chosen)
        let key = pairKey(typedFold: fw, chosenFold: fold(surface))
        guard !pairBan.contains(key) else { return }
        if pairCounts[fw]?[surface] == nil {
            if (pairCounts[fw]?.count ?? 0) >= pairMaxPerTyped {
                evictWeakestPair(inBucket: fw)
            }
            if pairTotalPairs >= pairMaxPairs {
                evictWeakestPairGlobal()
            }
        }
        var bucket = pairCounts[fw] ?? [:]
        bucket[surface, default: 0] += 1
        pairCounts[fw] = bucket
        pairSeen[key] = Date().timeIntervalSince1970
        savePairCounts()
    }

    /// Design §3.1: the boost — the last step of
    /// computeSuggestions. A My Words typed form is
    /// never boosted (rail R2); the memorised target is
    /// pinned to the front of the pool output regardless
    /// of score. updateSuggestions' own prepends (undo
    /// offer, quoted verbatim word) still land in front
    /// of it, exactly as shipped.
    private func pairMemoryBoost(_ list: [String], typedFold fp: String) -> [String] {
        if personal.contains(where: { fold($0) == fp }) { return list }
        guard let hit = pairBest(forFold: fp), hit.count >= 1 else { return list }
        var out = list.filter { fold($0) != fold(hit.surface) }
        out.insert(hit.surface, at: 0)
        return Array(out.prefix(8))
    }

    /// Design §3.2: the fire. Consulted only on a
    /// candidate-stage refusal; validity is re-checked
    /// in full before firing (the engine's guard order
    /// must never become memory's loophole), and the
    /// capitalisation is autoFix's own tail rule applied
    /// to the canonical surface.
    private func pairMemoryFire(for w: String) -> String? {
        let fw = fold(w)
        guard w.count >= 4 else { return nil }
        if w == w.uppercased() { return nil }
        if foldedESSet.contains(fw) || foldedENSet.contains(fw) { return nil }
        if foldedSeeds.contains(fw) { return nil }
        if personal.contains(where: { fold($0) == fw }) { return nil }
        if noCorrect.contains(fw) { return nil }
        guard let hit = pairBest(forFold: fw), hit.count >= pairFireK else { return nil }
        var fixed = hit.surface
        if let first = w.first, first.isUppercase {
            fixed = fixed.prefix(1).uppercased() + fixed.dropFirst()
        }
        return fixed
    }

    /// Design §4: an undone pair-memory fire erases the
    /// pairing and bans it (FIFO-capped) — and does NOT
    /// touch noCorrect. A different target for the same
    /// typed form stays pairable; only this pairing dies.
    private func pairMemoryBan(key: String) {
        let parts = key.split(separator: "\u{1}", omittingEmptySubsequences: false)
        if parts.count == 2 {
            let fw = String(parts[0]), fc = String(parts[1])
            if var bucket = pairCounts[fw] {
                for s in bucket.keys.filter({ fold($0) == fc }) {
                    bucket.removeValue(forKey: s)
                    pairSeen.removeValue(forKey: pairKey(typedFold: fw, chosenFold: fold(s)))
                }
                if bucket.isEmpty { pairCounts.removeValue(forKey: fw) }
                else { pairCounts[fw] = bucket }
            }
            pairSeen.removeValue(forKey: key)
            savePairCounts()
        }
        if !pairBan.contains(key) {
            pairBan.append(key)
            while pairBan.count > pairMaxBan { pairBan.removeFirst() }
            savePairBan()
        }
    }

    /// v0.42i (Brian): the missing-tilde fix. The corrector
    /// judges folded forms, so "comun" looked valid — it folds
    /// exactly like "común" — and never got its tilde. Rule:
    /// if what he typed is NOT itself a dictionary word, but
    /// exactly ONE dictionary word shares its folded form,
    /// that word is this word with its tilde (or its ñ): swap
    /// it in — comun -> común, tambien -> también, nino ->
    /// niño. If his form is itself a word (esta, tenia) or two
    /// words share the fold (esta / está), it is genuinely
    /// ambiguous: hands off. My Words and the seed words win
    /// over the swap, and after a swap the undo chip still
    /// offers his original back, like with any fix.
    /// The always-tilde patch list (Brian, v0.42i): typed
    /// form -> the only correct form. Kept tiny on purpose:
    /// every entry must be a form that is NEVER a real word
    /// without its tilde (tenia and papa are real words, so
    /// they can never enter this list).
    private static let alwaysTilde: [String: String] = [
        "tambien": "también",
        "musica": "música",
        "nino": "niño",
        "despues": "después",
        // v0.43i queue: the 2026-12-04 tilde audit (Brian) — every
        // fossilised tilde-less form whose ONLY correct form
        // carries the tilde, checked one by one against the
        // dictionary. Full audit: "Auditoría de tildes.md".
        "asi": "así",
        "aqui": "aquí",
        "ahi": "ahí",
        "dia": "día",
        "mio": "mío",
        "estan": "están",
        "senor": "señor",
        "senora": "señora",
        "montana": "montaña",
        "manana": "mañana",
        "nina": "niña",
        "ninos": "niños",
        "carino": "cariño",
        "pequeno": "pequeño",
    ]

    /// Patch entries that fire ONLY on the all-lowercase typed
    /// form (Brian, 2026-12-04): "montana" — capitalised it is
    /// the US state (a sentence almost never starts with the
    /// bare mountain, it takes its article: "La montaña...");
    /// lowercase mid-sentence it is always "montaña".
    private static let tildePatchLowercaseOnly: Set<String> = ["montana"]

    /// The Brian-approved tilde patch on its own (v0.43i):
    /// words whose tilde-less form already lives in the
    /// dictionary (fossilised there by the old subtitle lists)
    /// are never real words without their tilde, so they
    /// always get it: tambien -> también. Runs before the
    /// length guard (see autoFix). My Words and seeds win.
    private func tildePatch(for w: String, folded fw: String) -> String? {
        if personal.contains(where: { fold($0) == fw }) { return nil }
        let typed = w.lowercased()
        if seedWords.contains(typed) { return nil }
        if let forced = Self.alwaysTilde[typed],
           !(Self.tildePatchLowercaseOnly.contains(typed) && w != typed) {
            var fixed = forced
            if let first = w.first, first.isUppercase {
                fixed = fixed.prefix(1).uppercased() + fixed.dropFirst()
            }
            return fixed
        }
        return nil
    }

    /// v0.77i (LABLOG entry #53): TF-early — the
    /// 46 len-3 folds whose single ES surface
    /// bears a diacritic (mia->mía, tio->tío),
    /// locked out by tildeFix's length guard.
    /// Judged at the patch's seat under G1
    /// (typed == fold) + G2v3 (the oracle) +
    /// the capital gate, then the language
    /// roads: a decisive ES vote fires; the 15
    /// EN-risk folds (real English words: via,
    /// duo, rio) need stronger evidence — a
    /// retro-window vote, a lone ES-only
    /// neighbour, or both neighbours ES-strong
    /// — and what the forward roads cannot
    /// decide defers to tfEarlyRetro. Audited
    /// p.994 (R36,454/W223).
    private func tfEarlyFix(for w: String, folded fw: String) -> String? {
        guard let surface = BigramData.tfEarly[fw] else { return nil }
        guard tfEarlyVerdict(typed: w, folded: fw,
                             prevFolds: sentenceFoldsBefore(w),
                             nextFolds: [], terminated: false) == .fire
        else { return nil }
        return patternCapitalise(surface, like: w)
    }

    private enum TFEarlyVerdict { case fire, silent, wait }

    private func tfEarlyVerdict(typed w: String, folded fw: String,
                                prevFolds: [String], nextFolds: [String],
                                terminated: Bool) -> TFEarlyVerdict {
        if personal.contains(where: { fold($0) == fw }) { return .silent }
        if foldedSeeds.contains(fw) { return .silent }
        if seedWords.contains(w.lowercased()) { return .silent }
        // G1: never strip a diacritic he typed.
        guard w.lowercased() == fw else { return .silent }
        // v0.82i (LABLOG entry #58, item 1): the
        // len-3 plain-dominant folds (fio, uni)
        // reach their twin through this seat,
        // not tildeFix — the same determiner
        // stand-down applies (named deviation:
        // the spec named tildeFix; the census
        // rule covers every TF seat).
        if BigramData.twinPlainDominant.contains(fw),
           w == w.lowercased(),
           let last = prevFolds.last,
           BigramData.twinDeterminers.contains(last) { return .silent }
        // G2v3: the paradigm oracle (v4c).
        guard !BigramData.paradigmValid.contains(w.lowercased()) else { return .silent }
        // Capital gate: lowercase, or a capital at
        // the sentence's first word.
        if w != fw {
            let cap = fw.prefix(1).uppercased() + fw.dropFirst()
            guard w == cap && prevFolds.isEmpty else { return .silent }
        }
        func vote(_ tokens: [String]) -> String? {
            var es = 0, en = 0
            for t in tokens {
                let rES = pairRankES[t] ?? Int.max
                let rEN = pairRankEN[t] ?? Int.max
                if rES < rEN { es += 1 } else if rEN < rES { en += 1 }
            }
            if es >= 3 && es - en >= 2 { return "es" }
            if en >= 3 && en - es >= 2 { return "en" }
            return nil
        }
        func esStrong(_ f: String?) -> Bool {
            guard let f, foldedESSet.contains(f) else { return false }
            return (pairRankES[f] ?? Int.max) < (pairRankEN[f] ?? Int.max)
        }
        func esOnly(_ f: String?) -> Bool {
            guard let f else { return false }
            return foldedESSet.contains(f) && !foldedENSet.contains(f)
        }
        let dom = vote(prevFolds)
        if dom == "en" { return .silent }
        let prev1 = prevFolds.last
        let next1 = nextFolds.first
        if BigramData.tfEarlyEnRisk.contains(fw) {
            if dom == "es" { return .fire }
            // Retro window: prev[-3:] + next[:4].
            let window = Array(prevFolds.suffix(3)) + Array(nextFolds.prefix(4))
            if vote(window) == "es" { return .fire }
            if esOnly(prev1) || esOnly(next1) { return .fire }
            if esStrong(prev1) && esStrong(next1) { return .fire }
            // Undecided: the window may still grow.
            if !terminated && nextFolds.count < 4 { return .wait }
            return .silent
        }
        if dom == "es" { return .fire }
        if esStrong(prev1) { return .fire }
        if esStrong(next1) { return .fire }
        if !terminated && next1 == nil { return .wait }
        return .silent
    }

    /// v0.77i (LABLOG entry #53): the TF-early
    /// retro — census candidates before the
    /// typed word re-judged with their next
    /// folds in hand (the EN-risk deferral).
    /// A wait stops the scan, pattern 8's
    /// discipline.
    private func tfEarlyRetro(typed w: String, punct: Character?, terminated: Bool = false)
        -> (original: String, corrected: String, diaryTyped: String,
            diaryFinal: String, prevIsCandidate: Bool, fold: String)? {
        guard let ctx = textDocumentProxy.documentContextBeforeInput,
              ctx.hasSuffix(w) else { return nil }
        let (tokens, _, _) = p8Sentence(ctx)
        guard tokens.count >= 2, tokens.last?.surf == w else { return nil }
        let term = terminated || punct != nil
        for i in 0..<(tokens.count - 1) {
            let tok = tokens[i]
            guard let surface = BigramData.tfEarly[tok.fold] else { continue }
            if noCorrect.contains(tok.fold) { continue }
            let prevFolds = tokens[..<i].map { $0.fold }
            let nextFolds = tokens[(i + 1)...].map { $0.fold }
            switch tfEarlyVerdict(typed: tok.surf, folded: tok.fold,
                                  prevFolds: prevFolds, nextFolds: nextFolds,
                                  terminated: term) {
            case .wait:
                return nil
            case .silent:
                continue
            case .fire:
                let fixed = patternCapitalise(surface, like: tok.surf)
                let chars = Array(ctx)
                let suffix = String(chars[tok.end...])
                for _ in 0..<(chars.count - tok.start) {
                    textDocumentProxy.deleteBackward()
                }
                textDocumentProxy.insertText(fixed + suffix)
                localWord = w
                return (original: tok.surf + suffix, corrected: fixed + suffix,
                        diaryTyped: tok.surf, diaryFinal: fixed,
                        prevIsCandidate: i == tokens.count - 2, fold: tok.fold)
            }
        }
        return nil
    }

    private func tildeFix(for w: String, folded fw: String,
                          prev: [String] = []) -> String? {
        if personal.contains(where: { fold($0) == fw }) { return nil }
        // v0.82i (LABLOG entry #58, item 1): the
        // plain-dominant folds stand down after a
        // determiner here too — the ES list
        // carries only colón, so the unique-
        // sibling rule would fire the same wrong
        // twin one seat later. Lowercase typed
        // only: capitalised "Colon" still fires
        // Colón. The tap-word seat passes no
        // prev, so the bar keeps offering.
        if BigramData.twinPlainDominant.contains(fw),
           w == w.lowercased(),
           let last = prev.last,
           BigramData.twinDeterminers.contains(last) { return nil }
        let typed = w.lowercased()
        if seedWords.contains(typed) { return nil }
        // The tilde patch itself lives in tildePatch (it runs
        // earlier, before the length guard). What remains here
        // is the unique-sibling rule.
        guard let sibs = foldedSiblings[fw], sibs.count == 1,
              let only = sibs.first, only != typed else { return nil }
        // v0.70i (Corrector Lab Phase 9, LABLOG entry #39):
        // the two validity guards. The unique-sibling rule
        // fires only on surfaces ABSENT from both lists, so
        // a correct word the lists miss — "papás", whose
        // group holds only "papas"; "instalo", whose group
        // holds only "instaló" — was fired to its one wrong
        // sibling (Brian's S75: TF stripped his correct
        // "papás" twice). G1: never strip a diacritic he
        // typed (fire only when the typed surface carries
        // none — typed == its fold). G2v3: a typed surface
        // the corroborated paradigm oracle recognises as a
        // valid form (BigramData.paradigmValid) refuses.
        // Measured: the papás class sealed (1.855W -> 0),
        // the instalo class sealed (1.362W -> 0), corpora
        // wrongs 42 -> 24 (std) at a rights cost that is
        // overwhelmingly real verb twins demoted to chip
        // taps — the doctrine-consistent side (never change
        // a correct word; always offer a way back). TF
        // stays context-free; twin arbitration by frames
        // belongs to patterns 5/5b in the pattern stage.
        guard typed == fw else { return nil }
        guard !BigramData.paradigmValid.contains(typed) else { return nil }
        var fixed = only
        if let first = w.first, first.isUppercase {
            fixed = fixed.prefix(1).uppercased() + fixed.dropFirst()
        }
        return fixed
    }

    /// v0.50i (Corrector Lab Phase 4 — LABLOG entry #16;
    /// engine_v2.scrambled_tilde_fix, translated line for
    /// line): a word whose capitals are SCRAMBLED — some
    /// uppercase beyond the first letter, but not
    /// all-caps — is a typo by definition; no deliberate
    /// capitalisation looks like that. For a word of the
    /// EN-twin class (BigramData.twinClass: the folded
    /// form is itself an English word whose only Spanish
    /// surface bears the tilde), the English reading the
    /// valid-word guard protects loses its rationale, so
    /// the stage swaps in the accented twin,
    /// ALL-LOWERCASE — his case is noise and the fix
    /// does not try to preserve it (versiOn -> versión).
    /// Everything the tilde patch and tildeFix already
    /// reach stays theirs: this stage runs after them
    /// and only adds the twin class. Exclusions mirror
    /// theirs: My Words, the seeds, the never-correct
    /// list (checked at the call site) and the
    /// lowercase-only patch set — a scrambled moNtana
    /// keeps the US state's reading. Bench: 58 rows,
    /// the 9 twin positives pass only with the stage
    /// on, and the corpora stay identical to the
    /// shipped record.
    private func scrambledTwinFix(for w: String, folded fw: String) -> String? {
        if w == w.uppercased() { return nil }
        if !w.dropFirst().contains(where: { $0.isUppercase }) { return nil }
        if personal.contains(where: { fold($0) == fw }) { return nil }
        let typed = w.lowercased()
        if seedWords.contains(typed) { return nil }
        if Self.tildePatchLowercaseOnly.contains(typed) { return nil }
        guard let twin = BigramData.twinClass[fw] else { return nil }
        return twin.lowercased()
    }

    // MARK: - v0.48i: context patterns (Corrector Lab Phase 3)

    /// v0.48i (Corrector Lab Phase 3 — patterns_v1.py is the
    /// spec, LABLOG entry #12 the bench: pattern 1 scored
    /// 85/85 positives with 61/61 negatives held, pattern 2
    /// 16/16 with 12/12 held, ZERO violations): two
    /// enumerable context patterns. Each is a short
    /// reviewed list, a context test that must be
    /// UNAMBIGUOUS, and a swap between two known surfaces.
    /// Mixed or absent context is silence. The hard guards
    /// are checked first and re-checked inside each
    /// pattern, as the lab checks them: My Words
    /// (Principle #1), the seeds and noCorrect are never
    /// pattern targets; the Corrector switch gates the
    /// whole stage (autoFixDetailed only runs when it is
    /// on); all-caps words are intentions, the corrector's
    /// own standing rule; and the pair memory stores are
    /// never read or written here.
    /// v0.49i adds pattern 3 (como -> cómo, frames F1+F2
    /// only — Corrector Lab Phase 4, LABLOG entry #15)
    /// and the marked-token reader its question frame
    /// needs.
    /// v0.50i adds pattern 4 (determiner-twin — Corrector
    /// Lab Phase 4, LABLOG entry #16), the lowercase
    /// road into the same EN-twin class the scrambled
    /// stage in autoFixDetailed reads.

    /// The folded tokens before the just-completed word,
    /// in order — the patterns' only window on the
    /// sentence. Read from the document the same way
    /// previousWord reads the pair judge's context; if
    /// the document does not end with his word, there is
    /// no context and the patterns stay silent.
    // MARK: - v0.72i: -ción suffix stage (LABLOG #44)

    /// Every listed fold, sorted — the family
    /// witness searches stem prefixes by binary
    /// search instead of scanning the lists.
    private lazy var suffixSortedFolds: [String] =
        Array(Set(foldedES + foldedEN)).sorted()

    /// Listed ES folds carrying a -ción-class
    /// suffix: the known-prefix compound witness
    /// checks membership here.
    private lazy var suffixListedFolds: Set<String> =
        Set(foldedES.filter { suffixKind(of: $0) != nil })

    private func suffixKind(of fw: String) -> String? {
        if fw.hasSuffix("cion") { return "cion" }
        if fw.hasSuffix("sion") { return "sion" }
        if fw.hasSuffix("xion") { return "xion" }
        return nil
    }

    /// The -ción suffix rule (Corrector Lab Phase
    /// 9, LABLOG entry #44, V283): an unlisted
    /// -cion/-sion/-xion fold earns its tilde
    /// ("autocorreccion" -> "autocorrección")
    /// when the word family witnesses it — a
    /// listed stem-mate, a known-prefix compound
    /// over a listed suffix word, or an -ación
    /// over a listed -ar verb. Guards: G1 (a typed
    /// diacritic is never stripped), the swap
    /// block (a listed -sion twin refuses the
    /// -cion guess and back), the ED gate (a
    /// fired ED winner off the stem refuses), and
    /// the frame gate (an English-dominant
    /// previous word refuses — "the
    /// autocorreccion" stays). Consulted only
    /// after pair memory, on the candidate-stage
    /// refusal; channel .tf.
    private func suffixTildeFix(for w: String) -> String? {
        let fw = fold(w)
        guard fw.count >= 6, let kind = suffixKind(of: fw) else { return nil }
        if fw.hasSuffix("ciones") || fw.hasSuffix("siones") || fw.hasSuffix("xiones") {
            return nil
        }
        guard w.lowercased() == fw else { return nil }
        guard !foldedESSet.contains(fw), !foldedENSet.contains(fw) else { return nil }
        if personal.contains(where: { fold($0) == fw }) { return nil }
        if foldedSeeds.contains(fw) { return nil }
        if BigramData.paradigmValid.contains(w.lowercased()) { return nil }
        if noCorrect.contains(fw) { return nil }
        if kind == "cion" || kind == "sion" {
            let swapped = String(fw.dropLast(4)) + (kind == "cion" ? "sion" : "cion")
            if foldedESSet.contains(swapped) || foldedENSet.contains(swapped) {
                return nil
            }
        }
        let stem = String(fw.dropLast(3))
        var family = suffixFamilyWitness(stem: stem, excluding: fw)
        if !family {
            let prefixes = ["auto", "hiper", "re", "super", "inter", "micro",
                            "multi", "contra", "anti", "des", "pre", "sub",
                            "sobre", "co", "bi", "tri", "semi", "ultra",
                            "extra", "intra"]
            for p in prefixes where fw.hasPrefix(p) && fw.count > p.count {
                if suffixListedFolds.contains(String(fw.dropFirst(p.count))) {
                    family = true
                    break
                }
            }
        }
        if !family, fw.hasSuffix("acion") {
            family = foldedESSet.contains(String(fw.dropLast(5)) + "ar")
        }
        guard family else { return nil }
        let v = edVerdict(for: w, folded: fw)
        if v.fix != nil, let wf = v.winnerFold,
           !wf.hasPrefix(String(fw.dropLast(4))) { return nil }
        if let prev = contextFoldedTokens(before: w).last {
            let rES = pairRankES[prev] ?? Int.max
            let rEN = pairRankEN[prev] ?? Int.max
            if rEN < rES { return nil }
        }
        let target = String(fw.dropLast(2)) + "ó" + String(fw.suffix(1))
        return patternCapitalise(target, like: w)
    }

    /// A listed fold sharing the stem, other than
    /// the candidate itself (the candidate is
    /// unlisted by guard, but the search stays
    /// honest if the guards ever move).
    private func suffixFamilyWitness(stem: String, excluding fw: String) -> Bool {
        var lo = 0, hi = suffixSortedFolds.count
        while lo < hi {
            let mid = (lo + hi) / 2
            if suffixSortedFolds[mid] < stem { lo = mid + 1 } else { hi = mid }
        }
        var i = lo
        while i < suffixSortedFolds.count, suffixSortedFolds[i].hasPrefix(stem) {
            if suffixSortedFolds[i] != fw { return true }
            i += 1
        }
        return false
    }

    private func contextFoldedTokens(before w: String) -> [String] {
        let ctx = textDocumentProxy.documentContextBeforeInput ?? ""
        guard ctx.hasSuffix(w) else { return [] }
        var tokens: [String] = []
        var cur = ""
        for ch in ctx.dropLast(w.count) {
            if ch.isLetter { cur.append(ch) }
            else if !cur.isEmpty { tokens.append(fold(cur)); cur = "" }
        }
        if !cur.isEmpty { tokens.append(fold(cur)) }
        return tokens
    }

    /// The same window in the surfaces he typed —
    /// tokenised identically to contextFoldedTokens, so
    /// index i names the same word in both streams.
    /// Pattern 6 reads it where the fold cannot speak:
    /// "él" against the article "el", and a capitalised
    /// subject before "no" ("MyKeys no arreglo").
    private func contextSurfaceTokens(before w: String) -> [String] {
        let ctx = textDocumentProxy.documentContextBeforeInput ?? ""
        guard ctx.hasSuffix(w) else { return [] }
        var tokens: [String] = []
        var cur = ""
        for ch in ctx.dropLast(w.count) {
            if ch.isLetter { cur.append(ch) }
            else if !cur.isEmpty { tokens.append(cur); cur = "" }
        }
        if !cur.isEmpty { tokens.append(cur) }
        return tokens
    }

    /// The same window with the punctuation kept: folded
    /// word tokens in order, plus "¿" and the sentence-end
    /// marks (".", "?", "!") as tokens of their own —
    /// the stream the lab's benches carry as `prev`. Two
    /// readers need it: the como pattern (its question
    /// frame is made of "¿") and the pair stage's
    /// language vote (it reasons over the current
    /// sentence, so it needs the sentence ends). Every
    /// other mark is just a separator.
    private func contextMarkedTokens(before w: String) -> [String] {
        let ctx = textDocumentProxy.documentContextBeforeInput ?? ""
        guard ctx.hasSuffix(w) else { return [] }
        var tokens: [String] = []
        var cur = ""
        func flush() {
            if !cur.isEmpty { tokens.append(fold(cur)); cur = "" }
        }
        for ch in ctx.dropLast(w.count) {
            if ch.isLetter { cur.append(ch) }
            else if ch == "¿" || ch == "." || ch == "?" || ch == "!" {
                flush()
                tokens.append(String(ch))
            } else { flush() }
        }
        flush()
        return tokens
    }

    /// Keep his capitalisation: an initial capital on the
    /// typed word moves to the swap (the lab's
    /// _capitalise_like; tildeFix does the same inline).
    private func patternCapitalise(_ fixed: String, like typed: String) -> String {
        if let first = typed.first, first.isUppercase {
            return fixed.prefix(1).uppercased() + fixed.dropFirst()
        }
        return fixed
    }

    /// The stage: pattern 1, then pattern 6 (the
    /// verb-tense frames, v0.71i, LABLOG entry #42 —
    /// directly after pattern 1, whose subjunctive veto
    /// it defers to), then pattern 2, then pattern 3 —
    /// the lab's pattern_context order, with como
    /// admitted in v0.49i — then pattern 4, the
    /// determiner-twin (v0.50i), then patterns 5 and
    /// 5b, the Phase 9 determiner arbitrations
    /// (v0.70i, LABLOG entry #39). Since v0.71i the
    /// stage answers to its frame-level blacklist
    /// (LABLOG entry #41), not the fold-level
    /// noCorrect. Returns the swapped
    /// surface or nil.
    private func patternContextFix(for w: String, folded fw: String, punct: Character? = nil) -> String? {
        if personal.contains(where: { fold($0) == fw }) { return nil }
        if foldedSeeds.contains(fw) { return nil }
        if w.count >= 2 && w == w.uppercased() { return nil }
        let prev = contextFoldedTokens(before: w)
        // v0.71i (LABLOG entry #41): the frame-level
        // pattern blacklist — a fire is blocked iff
        // (prev_last_fold, typed_fold) stands in it.
        // The fold-level noCorrect no longer gates this
        // stage (see autoFixDetailed); My Words above
        // still do (Principle #1).
        let frameKey = (prev.last ?? "") + "\u{1}" + fw
        if patternBlacklist.contains(frameKey) { return nil }
        if let r = patternSubjunctive(prev: prev, typed: w) { return r }
        // v0.71i (LABLOG entry #42): pattern 6, the
        // verb-tense frames — after pattern 1, whose
        // subjunctive veto and repaired PAST direction
        // speak first.
        if let r = patternTenseFrames(prev: prev, prevSurf: contextSurfaceTokens(before: w), typed: w, punct: punct) { return r }
        if let r = patternAgreement(prev: prev, typed: w) { return r }
        if let r = patternComo(typed: w) { return r }
        // v0.76i (LABLOG entry #49): pattern 8's
        // forward road — interrogative/estar twins
        // decidable at the word's own completion
        // (terminator punctuation is the lookahead;
        // the rest defers to the retro below).
        if let r = pattern8Forward(prev: prev, typed: w, punct: punct) { return r }
        // v0.77i (LABLOG entry #51): pattern 9's
        // forward road — porque/porqué decidable
        // at their own completion.
        if let r = pattern9Forward(prev: prev, typed: w, punct: punct) { return r }
        // v0.78i (LABLOG entry #54): pattern 11's
        // forward road — ES-03 diacritics decidable
        // at their own completion.
        if let r = pattern11Forward(prev: prev, typed: w, punct: punct) { return r }
        // v0.79i (LABLOG entry #55): pattern 12's
        // forward road — adjective agreement decidable
        // at its own completion when the terminator
        // makes the next-token guards read END.
        if let r = pattern12Forward(prev: prev, typed: w, punct: punct) { return r }
        if let r = patternDeterminerTwin(prev: prev, typed: w) { return r }
        // v0.78i (LABLOG entry #54): the cayó clitic
        // frame — twinClass's seat with clitic prevs.
        if let r = patternCliticTwin(prev: prev, typed: w) { return r }
        if let r = patternDeterminerGender(prev: prev, typed: w) { return r }
        if let r = patternDeterminerPOS(prev: prev, typed: w) { return r }
        // v0.72i (LABLOG entry #43): pattern 7, the EN
        // contraction frames — last in the stage; its
        // folds are disjoint from the ES patterns'
        // tables, and its own ES-vote gate keeps it
        // out of Spanish frames.
        if let r = patternContractions(prev: prev, typed: w, punct: punct) { return r }
        return nil
    }

    /// PATTERN 1 — the que-subjunctive swap. For -ar verbs
    /// the 1st-person preterite (arreglé) and the present
    /// subjunctive (arregle) are fold-twins: same folded
    /// form, two dictionary surfaces differing only in the
    /// final tilde. Context decides which one the sentence
    /// wants (patternContextClass): in a subjunctive frame
    /// the preterite becomes the subjunctive; in a past
    /// frame the subjunctive form gains its tilde. The
    /// twin pairs ship as DATA in BigramData — 945
    /// infinitive-anchored pairs — never as morphology
    /// rules. (patterns_v1.pattern_subjunctive.)
    private func patternSubjunctive(prev: [String], typed w: String) -> String? {
        let fw = fold(w)
        if personal.contains(where: { fold($0) == fw }) { return nil }
        guard let pair = BigramData.twinPairs[fw] else { return nil }
        let low = w.lowercased()
        guard low == pair.pret || low == pair.subj else { return nil }
        let frame = patternContextClass(prev)
        if frame == .subj && low == pair.pret {
            return patternCapitalise(pair.subj, like: w)
        }
        if frame == .past && low == pair.subj {
            // v0.71i (LABLOG entry #42): the PAST
            // direction's repair. As shipped it fired
            // "ayer por la tarde" -> "tardé" (bench
            // R313/W229, p.58): a past marker in the
            // window is not a verb frame when a pure
            // determiner stands immediately before the
            // word, and 33 folds are priced out of the
            // swap entirely. With both gates the bench
            // reads R279/W31. The SUBJ direction above
            // is untouched.
            if let last = prev.last, BigramData.pattern6PureDet.contains(last) { return nil }
            if BigramData.pattern6AExcl.contains(fw) { return nil }
            return patternCapitalise(pair.pret, like: w)
        }
        return nil
    }

    private enum PatternFrame { case subj, past }

    /// Which frame the sentence is in — the lab's
    /// _context_class. SUBJ: one of the 71 triggers
    /// (volition verbs, already-subjunctive forms) stands
    /// in the 8 tokens before the last "que" preceding
    /// the typed word ("que" itself searched in the last
    /// 8 tokens). PAST: a past marker (ayer, anoche,
    /// anteayer) in the last 6 tokens and no subjunctive
    /// trigger. Anything else: no frame, hands off.
    private func patternContextClass(_ prev: [String]) -> PatternFrame? {
        var qi: Int? = nil
        var i = prev.count - 1
        while i >= 0 && i >= prev.count - 8 {
            if prev[i] == "que" { qi = i; break }
            i -= 1
        }
        if let q = qi {
            let lo = max(0, q - 8)
            if prev[lo..<q].contains(where: { BigramData.patternTriggers.contains($0) }) {
                return .subj
            }
        }
        if prev.suffix(6).contains(where: { BigramData.patternPastMarkers.contains($0) }) {
            return .past
        }
        return nil
    }

    /// PATTERN 6 — the verb-tense frames (Corrector
    /// Lab Phase 9, LABLOG entry #42; experiments42e's
    /// finals). Valid plain surfaces that are also verb
    /// forms — the subjunctive/present/imperfect twins
    /// TF's guards correctly refuse ("la guarde" for
    /// guardé, "no sabia" for sabía) — swapped only
    /// where the left context's frame decides the tense.
    /// Three reviewed tables (BigramData.pattern6A/B/C);
    /// the typed word must equal the plain surface
    /// exactly and be lowercase (pattern 5's gate).
    /// Bench (OPUS, 869,189 occurrences): A R16,214/
    /// W1,669, B R3,552/W402, C per-twin R4,150/W299,
    /// R4,367/W266, R249/W36 — the wrongs audited as
    /// mostly subtitle tilde-omission noise (a plain
    /// reading grammatically impossible in its frame).
    /// Runs after pattern 1, whose subjunctive veto
    /// speaks first; My Words and the frame blacklist
    /// gate it in patternContextFix.
    private func patternTenseFrames(prev: [String], prevSurf: [String], typed w: String, punct: Character? = nil) -> String? {
        guard w == w.lowercased() else { return nil }
        let fw = fold(w)
        let frameClass = patternContextClass(prev)
        // Shape A — preterite 1sg -é against subjunctive
        // -e. Gates: no subjunctive frame, no 3sg-subject
        // evidence (the preterite is 1sg), no pure
        // determiner immediately before. Fire on a past
        // frame, a past anchor, a si-chain, or lic4 —
        // a clitic frame with no subjunctive licensor
        // anywhere in the left context.
        if let row = BigramData.pattern6A[fw], w == row.plain {
            let s6 = prev.suffix(6)
            let lic4 = (prev.last.map { BigramData.pattern6Clitics.contains($0) } ?? false)
                && !prev.contains("que")
                && !s6.contains(where: { BigramData.pattern6Licensors.contains($0) })
                && !patternAnchorBigram(prev, "tal", "vez")
                && !patternAnchorBigram(prev, "en", "cuanto")
                && !patternAnchorBigram(prev, "tan", "pronto")
                && !patternAnchorBigram(prev, "en", "caso")
                && !patternCliticChain(prev, "no")
            if frameClass != .subj,
               !prev.suffix(3).contains(where: { $0 == "ella" || $0 == "usted" }),
               !prevSurf.suffix(3).contains(where: { $0.lowercased() == "él" }),
               !(prev.last.map { BigramData.pattern6PureDet.contains($0) } ?? false),
               frameClass == .past || s6.contains("recien")
                || patternAnchorBigram(prev, "otro", "dia")
                || patternAnchorBigram(prev, "semana", "pasada")
                || patternAnchorBigram(prev, "mes", "pasado")
                || patternAnchorBigram(prev, "ano", "pasado")
                || patternCliticChain(prev, "si") || lic4 {
                return row.past
            }
        }
        // Ya-register frames (LABLOG entry #55,
        // experiments55d's v2 gates): the é-twins
        // Shape A's anchors miss — "ya instale",
        // "ayer compre", "que te mostre" — fired by
        // register evidence: R-ya (ya with only
        // clitics between), R-past (ayer/anoche/
        // anteayer/antier/esta mañana), R-clitic-e
        // (clitic prev), R-chain (an earlier
        // accented twin in the sentence). Guards:
        // determiner/de/al/del prev, preposition
        // prev (the viaje noun class), "no" within
        // three, clause-initial "!", and the
        // licensor window — a licensor blocks only
        // subjunctive-plausible folds
        // (p6SubjPlausible), so "que te mostre"
        // fires mostré. Ó-twins stay Shape B's.
        // Windows read the current sentence
        // (p8Sentence), as the bench read them.
        if let past = registerTwinPast(fw), w == fw {
            if let r = patternRegisterFrames(typed: w, past: past, punct: punct) {
                return r
            }
        }
        // Shape B — preterite 3sg -ó against present
        // 1sg -o. Gates: no determiner immediately
        // before (the noun reading), no "yo" near (the
        // 1sg reading), no subjunctive frame. Fire on a
        // 3sg person-chain (ella/usted/él with only
        // clitics or "no" between), on "no" behind a
        // capitalised subject ("MyKeys no arreglo" —
        // bench-blind on a lowercased corpus; the frame
        // rests on Brian's specimen and the proper-name
        // argument), or on a past anchor with no
        // determiner in the last three.
        if let row = BigramData.pattern6B[fw], w == row.plain {
            if let last = prev.last,
               !BigramData.pattern6Det.contains(last),
               !prev.suffix(4).contains("yo"),
               frameClass != .subj {
                var chain = false
                for back in 1...4 {
                    let idx = prev.count - back
                    guard idx >= 0 else { break }
                    let isSubject = prev[idx] == "ella" || prev[idx] == "usted"
                        || (idx < prevSurf.count && prevSurf[idx].lowercased() == "él")
                    if isSubject,
                       prev[(idx + 1)...].allSatisfy({ BigramData.pattern6Clitics.contains($0) || $0 == "no" }) {
                        chain = true
                        break
                    }
                }
                let subjNoCap = last == "no" && prevSurf.count >= 2
                    && prevSurf[prevSurf.count - 2].first?.isUppercase == true
                let anchors = frameClass == .past
                    && !prev.suffix(3).contains(where: { BigramData.pattern6Det.contains($0) })
                if chain || subjNoCap || anchors {
                    return row.past
                }
            }
        }
        // Shape C — the three imperfect twins. Gates:
        // no determiner and no copula immediately before
        // (the noun/adjective readings); "hacia" behind
        // a motion verb is the preposition. tenia/sabia
        // fire on no/person/si frames; hacia on
        // no/person only (the si frame priced negative).
        if let past = BigramData.pattern6C[fw], w == fw {
            if let last = prev.last,
               !BigramData.pattern6Det.contains(last),
               !BigramData.pattern6Copulas.contains(last) {
                let person = last == "yo" || last == "ella" || last == "usted"
                    || prevSurf.last?.lowercased() == "él"
                if fw == "hacia" {
                    if !BigramData.pattern6Motion.contains(last), last == "no" || person {
                        return past
                    }
                } else if last == "no" || person || patternCliticChain(prev, "si") {
                    return past
                }
            }
        }
        return nil
    }

    /// The ya-register twin table read: pattern6A's
    /// past surface, else a twinClass é-twin
    /// (experiments55d's TWINS2 é side).
    private func registerTwinPast(_ fw: String) -> String? {
        if let row = BigramData.pattern6A[fw] { return row.past }
        if let twin = BigramData.twinClass[fw], twin.hasSuffix("é"), fw.hasSuffix("e") {
            return twin
        }
        return nil
    }

    /// R-chain's evidence read: the token's surface
    /// IS an accented twin (any kind — experiments55d
    /// prev_pret reads TWINS2 whole).
    private func registerChainEvidence(_ tok: P8Token) -> Bool {
        if let row = BigramData.pattern6A[tok.fold] { return tok.surf == row.past }
        if let row = BigramData.pattern6B[tok.fold] { return tok.surf == row.past }
        if let twin = BigramData.twinClass[tok.fold] { return tok.surf == twin }
        return false
    }

    /// The ya-register frames (LABLOG entry #55).
    /// Sentence-local windows, as the bench read
    /// them; the typed word is the sentence's last
    /// token.
    private func patternRegisterFrames(typed w: String, past: String,
                                       punct: Character?) -> String? {
        let fw = fold(w)
        guard let ctx = textDocumentProxy.documentContextBeforeInput,
              ctx.hasSuffix(w) else { return nil }
        let (tokens, _, _) = p8Sentence(ctx)
        guard tokens.last?.surf == w else { return nil }
        let folds = tokens.map { $0.fold }
        let i = folds.count - 1
        let prev1 = i >= 1 ? folds[i - 1] : nil
        // Guards.
        let detPoss = Set(BigramData.p12DetGN.keys).union(
            ["mi", "tu", "su", "mis", "tus", "sus", "al", "del", "de"])
        if let prev1 {
            if detPoss.contains(prev1) { return nil }
            if BigramData.p6RegisterPreps.contains(prev1) { return nil }
        }
        if folds[max(0, i - 3)..<i].contains("no") { return nil }
        if i == 0 && punct == "!" { return nil }
        let licensorNear = folds[max(0, i - 6)..<i].contains(
            where: { BigramData.p6RegisterLicensors.contains($0) })
        if licensorNear && BigramData.p6SubjPlausible.contains(fw) {
            return nil
        }
        // R-ya: ya within six, only clitics between.
        var yaClitic = false
        for d in 1...6 where i - d >= 0 {
            if folds[i - d] == "ya" {
                yaClitic = folds[(i - d + 1)..<i].allSatisfy(
                    { BigramData.pattern6Clitics.contains($0) })
                break
            }
        }
        if yaClitic { return past }
        // R-past: a past marker within eight. The
        // bench's scan stops at the NEAREST marker:
        // recién and esta tarde/noche stand in the
        // window without firing (present readings
        // real), and they shadow an ayer behind them.
        var pastNear = false
        for d in 1...8 where i - d >= 0 {
            let t = folds[i - d]
            if ["ayer", "anoche", "anteayer", "antier"].contains(t) {
                pastNear = true
                break
            }
            if t == "recien" { break }
            if ["manana", "tarde", "noche"].contains(t), i - d >= 1,
               ["esta", "esa"].contains(folds[i - d - 1]) {
                pastNear = t == "manana"
                break
            }
        }
        if pastNear { return past }
        // R-clitic-e: a clitic immediately before.
        if let prev1, BigramData.pattern6Clitics.contains(prev1) {
            return past
        }
        // R-chain: an earlier accented twin stands
        // in the sentence.
        if tokens[..<i].contains(where: { registerChainEvidence($0) }) {
            return past
        }
        return nil
    }

    /// target + [clitic]* + twin: the target stands
    /// within three tokens back with only clitics
    /// between (the lab's _clitic_chain).
    private func patternCliticChain(_ prev: [String], _ target: String) -> Bool {
        for back in 1...3 {
            let idx = prev.count - back
            guard idx >= 0 else { return false }
            if prev[idx] == target,
               prev[(idx + 1)...].allSatisfy({ BigramData.pattern6Clitics.contains($0) }) {
                return true
            }
        }
        return false
    }

    /// The bigram stands adjacent inside the last six
    /// tokens (the lab's _anchor_bigram).
    private func patternAnchorBigram(_ prev: [String], _ a: String, _ b: String) -> Bool {
        let seg = Array(prev.suffix(6))
        guard seg.count >= 2 else { return false }
        for i in 0..<(seg.count - 1) where seg[i] == a && seg[i + 1] == b {
            return true
        }
        return false
    }

    /// PATTERN 2 — feminine adjective number agreement.
    /// One of the 55 hand-reviewed feminine adjectives
    /// (BigramData.patternAdjFemFolds — the hand list IS
    /// the mechanism; the generated superset was measured
    /// and rejected in the lab because it fires on nouns
    /// and verb forms) gains its -s when the governing
    /// context is unambiguously plural. The plural
    /// surface must exist in the dictionary.
    /// (patterns_v1.pattern_agreement, translated line
    /// for line.)
    private func patternAgreement(prev: [String], typed w: String) -> String? {
        let fw = fold(w)
        if personal.contains(where: { fold($0) == fw }) { return nil }
        guard BigramData.patternAdjFemFolds.contains(fw), !fw.hasSuffix("s") else { return nil }
        let pluralFold = fw + "s"
        guard foldedESSet.contains(pluralFold),
              let surface = foldedSiblings[pluralFold]?.first else { return nil }
        let (v1, weak) = patternAgreementScan(prev, 1)
        if v1 == .block { return nil }
        if v1 != .fire {
            let (v2, _) = patternAgreementScan(prev, 2)
            if v2 == .block { return nil }
            if v2 != .fire {
                guard weak, prev.count >= 2,
                      BigramData.patternPluralDet.contains(prev[prev.count - 2])
                else { return nil }
            }
        }
        return patternCapitalise(surface, like: w)
    }

    private enum PatternScan { case fire, block }

    /// (verdict, weak) for the token i places back — the
    /// lab's scan(). A feminine plural determiner vouches
    /// at once; a gender-free plural determiner (mis, tus,
    /// sus) directly before the adjective is itself the
    /// plural evidence; a masculine or singular marker
    /// blocks outright; a plural-looking noun in -as
    /// vouches, in -os blocks, in -es is only weak
    /// evidence (gender-blind once folded, it needs a
    /// feminine determiner one token further back).
    private func patternAgreementScan(_ prev: [String], _ i: Int) -> (verdict: PatternScan?, weak: Bool) {
        guard prev.count >= i else { return (nil, false) }
        let tok = prev[prev.count - i]
        if BigramData.patternPluralDet.contains(tok) { return (.fire, false) }
        if BigramData.patternNeutralDet.contains(tok) {
            return i == 1 ? (.fire, false) : (nil, false)
        }
        if BigramData.patternSingularDet.contains(tok) || BigramData.patternMascDet.contains(tok) {
            return (.block, false)
        }
        if patternPluralLooking(tok) {
            if tok.hasSuffix("os") { return (.block, false) }
            if tok.hasSuffix("as") { return (.fire, false) }
            return (nil, true)
        }
        return (nil, false)
    }

    /// A dictionary word that looks like a plural noun:
    /// stripping -s (or -es) lands on another dictionary
    /// word. (The lab's _plural_looking, on folded
    /// tokens.)
    private func patternPluralLooking(_ tok: String) -> Bool {
        guard tok.count >= 4, foldedESSet.contains(tok) else { return false }
        if foldedESSet.contains(String(tok.dropLast())) { return true }
        return tok.hasSuffix("es") && foldedESSet.contains(String(tok.dropLast(2)))
    }

    /// PATTERN 3 — como -> cómo, only in the two frames
    /// where the sentence leaves no other reading
    /// (Corrector Lab Phase 4, LABLOG entry #15;
    /// experiments15's pattern_como at its shipped
    /// configuration — 10/10 positives, 0/16 negative
    /// violations):
    ///   F1  question-initial: an unmatched "¿" opens
    ///       the current sentence and only connectors
    ///       (y, o, pues, entonces, bien) stand between
    ///       it and the typed word. Mid-question "como"
    ///       can still mean "like" (¿comes como yo?), so
    ///       the frame demands the initial position.
    ///   F2  knowledge: "no" + se / sabes / sabe /
    ///       sabemos / saben immediately before, or
    ///       "ya se".
    /// Bare sabes/sabe as a trigger and the
    /// perception-verb frames were measured and
    /// REJECTED in the lab — the evidence that decides
    /// them is the word AFTER como, which a
    /// completion-time stage has not seen — so they are
    /// deliberately absent here. Only the exact surface
    /// "como" (any capitalisation) is a candidate; My
    /// Words are untouchable, as in every pattern
    /// (and the frame blacklist gates the stage).
    private func patternComo(typed w: String) -> String? {
        let fw = fold(w)
        if personal.contains(where: { fold($0) == fw }) { return nil }
        guard w.lowercased() == "como" else { return nil }
        let prev = contextMarkedTokens(before: w)
        // F1 — question-initial: the last "¿" in the
        // current sentence (no sentence-end mark after
        // it) with only connectors between it and the
        // typed word.
        var qi: Int? = nil
        var i = prev.count - 1
        while i >= 0 {
            if prev[i] == "." || prev[i] == "?" || prev[i] == "!" { break }
            if prev[i] == "¿" { qi = i; break }
            i -= 1
        }
        let connectors: Set<String> = ["y", "o", "pues", "entonces", "bien"]
        if let q = qi, prev[(q + 1)...].allSatisfy({ connectors.contains($0) }) {
            return patternCapitalise("cómo", like: w)
        }
        // F2 — knowledge frames.
        let knowNo: Set<String> = ["se", "sabes", "sabe", "sabemos", "saben"]
        if prev.count >= 2 {
            let last = prev[prev.count - 1], before = prev[prev.count - 2]
            if before == "no" && knowNo.contains(last) {
                return patternCapitalise("cómo", like: w)
            }
            if before == "ya" && last == "se" {
                return patternCapitalise("cómo", like: w)
            }
        }
        return nil
    }

    /// PATTERN 4 — determiner-twin (Corrector Lab
    /// Phase 4, LABLOG entry #16; experiments16's
    /// pattern_determiner at its adopted set — core
    /// articles + demonstratives + possessives, 26):
    /// the lowercase road into the same EN-twin class
    /// the scrambled-twin stage reads. A word of the
    /// class typed as its plain folded form —
    /// all-lowercase, unaccented — straight after one
    /// of the 26 Spanish determiners
    /// (BigramData.twinDeterminers) is the Spanish
    /// word missing its tilde: "la version" ->
    /// "la versión", "el ingles" -> "el inglés". The
    /// determiner gate carries the safety, not the
    /// class: English frames ("the version", "my
    /// version") and bare prepositions ("a version",
    /// "de version" — "a" is deliberately not in the
    /// set) never fire, and the lowercase gate keeps
    /// names and titles out ("la Version" stays).
    /// Bench: 13/13 fires, 0 violations under the
    /// adopted set. My Words and the never-correct
    /// list are untouchable, as in every pattern.
    private func patternDeterminerTwin(prev: [String], typed w: String) -> String? {
        let fw = fold(w)
        if personal.contains(where: { fold($0) == fw }) { return nil }
        guard w == w.lowercased(), fw == w else { return nil }
        // v0.82i (LABLOG entry #58, item 1): the
        // plain-dominant folds (el colon, el
        // cerro...) — after a determiner the
        // plain reading wins the census, so the
        // determiner road stands down and the
        // bar chip offers the accented twin.
        if BigramData.twinPlainDominant.contains(fw) { return nil }
        guard let twin = BigramData.twinClass[fw] else { return nil }
        guard let last = prev.last, BigramData.twinDeterminers.contains(last) else { return nil }
        return twin
    }

    /// v0.78i (LABLOG entry #54, item 3): the
    /// cayó clitic frame — the five irregular-1sg
    /// folds (cayo, oyo, sento, mostro, cerro)
    /// whose plain form has no verb reading at
    /// all (caigo/oigo/siento/muestro/cierro), so
    /// after a clitic prev only the preterite
    /// stands: "se me cayo" -> "se me cayó". The
    /// other 21 priced folds keep real 1sg
    /// presents and stay silent (pattern 6's
    /// Shape B owns their preterite readings).
    /// Same gates as the determiner twin: plain
    /// lowercase surface, My Words untouchable.
    private func patternCliticTwin(prev: [String], typed w: String) -> String? {
        let fw = fold(w)
        if personal.contains(where: { fold($0) == fw }) { return nil }
        guard w == w.lowercased(), fw == w else { return nil }
        guard let acc = BigramData.p11CliticFolds[fw] else { return nil }
        guard let last = prev.last,
              BigramData.p11CliticPrevs.contains(last) else { return nil }
        return acc
    }

    /// PATTERN 5 — determiner-gender arbitration
    /// (Corrector Lab Phase 9, LABLOG entry #39;
    /// experiments39d's pattern5 at its STRICT reading).
    /// Brian's rule, stated 2026-12-06: "las papas" is
    /// the potatoes, "los papás" is the dads — the
    /// article's gender decides the twin. For the four
    /// reviewed fold groups (BigramData.pattern5Groups:
    /// papa/papas/ira/maharaja, RAE-verified), the
    /// surface uniquely matching the previous
    /// determiner's (gender, number) fires when it
    /// differs from the typed surface. STRICT: any
    /// other surface also carrying that gender — even
    /// as a secondary reading — blocks the fire, so
    /// "los papas" stays silent (the pope-plural
    /// residue; the bar offers papás) and "el papa"
    /// stays silent (pope-safe). The lenient reading
    /// was priced and rejected under the
    /// never-change-a-correct-word doctrine. irá is
    /// marked verb in the table and never matches as
    /// a noun: "la irá" -> "la ira", "el ira" silent.
    /// Bench: strict det-frame 160/160 on the shipped
    /// table (560/560 over the full census it was
    /// reviewed from). The typed word must be
    /// lowercase (the lab's gate); capitalisation is
    /// preserved via patternCapitalise. My Words are
    /// untouchable, as in every pattern (and the
    /// frame blacklist gates the stage).
    private func patternDeterminerGender(prev: [String], typed w: String) -> String? {
        let fw = fold(w)
        if personal.contains(where: { fold($0) == fw }) { return nil }
        guard w == w.lowercased() else { return nil }
        guard let group = BigramData.pattern5Groups[fw],
              let last = prev.last,
              let gn = BigramData.detGenderNumber[last] else { return nil }
        let matches = group.filter { !$0.verb && $0.number == gn.n && $0.genders.contains(gn.g) }
        guard matches.count == 1, matches[0].surface != w else { return nil }
        return patternCapitalise(matches[0].surface, like: w)
    }

    /// PATTERN 5b — determiner-POS arbitration
    /// (Corrector Lab Phase 9, LABLOG entry #39;
    /// experiments39e's pattern5b). The verb twins
    /// tildeFix's G2v3 guard now protects (instalo,
    /// publico, sabia) are arbitrated by FRAME, not by
    /// counts — the bigram tables are fold-level and
    /// can never separate fold-twins (entry #39, M3):
    ///   FWD  a plain oracle-valid twin straight after
    ///        a determiner matching its accented
    ///        sibling-as-noun can only be the noun:
    ///        "el publico" -> "el público" (129 forms).
    ///   REV  the accented sibling straight after
    ///        "yo" can only be the verb: "yo público"
    ///        -> "yo publico". Entry #54's repair
    ///        (v0.78i) cut REV to 30 attestation-
    ///        priced yo-keys: the shipped 403-key
    ///        pronoun gate stripped attested-correct
    ///        forms after ella/usted/... ("ella
    ///        empezó"), and é-keys' plains are
    ///        subjunctives, not 1sg presents.
    /// Patterns may swap valid surfaces under frames;
    /// TF's guards do not bind this stage. My Words
    /// are untouchable, as in every pattern (and
    /// the frame blacklist gates the stage).
    private func patternDeterminerPOS(prev: [String], typed w: String) -> String? {
        let fw = fold(w)
        if personal.contains(where: { fold($0) == fw }) { return nil }
        guard w == w.lowercased(), let last = prev.last else { return nil }
        if w == fw, let e = BigramData.pattern5bFwd[fw],
           let gn = BigramData.detGenderNumber[last],
           e.genders.isEmpty || e.genders.contains(gn.g),
           e.number == gn.n {
            return e.sibling
        }
        // v0.78i (LABLOG entry #54): REV is gated
        // to prev == "yo" — the shipped pronoun
        // gate stripped attested-correct forms
        // ("ella empezó"); only the 30 priced
        // yo-keys remain.
        if last == "yo",
           let plain = BigramData.pattern5bRev[w] {
            return plain
        }
        return nil
    }

    /// PATTERN 7 — English contraction frames
    /// (Corrector Lab Phase 9, LABLOG entry #43;
    /// experiments43j's rules of record). Brian
    /// types English without apostrophes ("Im",
    /// "ill", "cant"); the lab priced three layers
    /// over 7.4M subtitle lines:
    ///   A  51 folds whose plain reading is dead
    ///      (im, dont, ...) — auto-fire at the
    ///      word's own completion.
    ///   L  12 living twins (ill, cant, ...) fired
    ///      only when the LEFT context already
    ///      decides (sentence start, subject,
    ///      think-verbs).
    ///   B  the same 12 judged RETROACTIVELY at
    ///      the next word's space completion, when
    ///      the deciding verb has arrived
    ///      (pattern7Retro).
    /// Per-row block sets keep the plain readings
    /// ("I feel ill", "a well-known ..."), a
    /// comma/semicolon/colon completion refuses
    /// the twin layers (a comma closes the clause
    /// the verb would have opened), and an
    /// ES-vote gate keeps Spanish sentences out.
    /// patternContextFix's gates (My Words, seeds,
    /// all-caps, frame blacklist) already ran.
    private func pattern7CapitalisedOK(_ w: String) -> Bool {
        if w == w.lowercased() { return true }
        guard let f = w.first else { return false }
        return f.isUppercase && String(w.dropFirst()) == w.dropFirst().lowercased()
    }

    /// The ES-vote gate (entry #43): over the last
    /// six context words, Spanish function words
    /// must not outvote English ones — a Spanish
    /// sentence is never contraction territory.
    private func pattern7EsDominant(_ prev: [String]) -> Bool {
        let p = Array(prev.suffix(6))
        let es = p.filter { BigramData.pattern7EsFunc.contains($0) }.count
        let en = p.filter { BigramData.pattern7EnFunc.contains($0) }.count
        return es > en && es >= 2
    }

    /// Sentence-initial test for the pattern-7
    /// frames, read from the marked token stream:
    /// the last marked token is a sentence ender,
    /// or no word token precedes at all.
    private func pattern7SentenceInitial(marked: [String]) -> Bool {
        if let last = marked.last, last == "." || last == "?" || last == "!" {
            return true
        }
        return marked.allSatisfy { $0 == "." || $0 == "?" || $0 == "!" || $0 == "¿" }
    }

    /// The per-row block sets (entry #43): contexts
    /// where the plain reading lives. `next` is
    /// nil in layer L (the deciding word has not
    /// arrived; next-word terms simply do not
    /// apply yet) and the folded next word in the
    /// retro branch.
    private func pattern7Blocked(fold nf: String, prev: [String], next: String?) -> Bool {
        let p1 = prev.last ?? ""
        let p2 = prev.count >= 2 ? prev[prev.count - 2] : ""
        let sickChain = prev.suffix(3).contains {
            BigramData.pattern7CopulaSick.contains($0) || BigramData.pattern7DegreeSick.contains($0)
        }
        switch nf {
        case "ill":
            return BigramData.pattern7CopulaSick.contains(p1)
                || BigramData.pattern7DegreeSick.contains(p1)
                || BigramData.pattern7DetNoun.contains(p1)
                || ["will", "can", "could"].contains(p1)
                || sickChain
        case "id":
            return BigramData.pattern7DetNoun.contains(p1)
                || next == "a" || next == "an"
        case "cant":
            return BigramData.pattern7DetNoun.contains(p1)
        case "wont":
            return ["is", "was", "are", "were", "be", "been", "being", "as"].contains(p1)
                || BigramData.pattern7DetNoun.contains(p1)
        case "lets":
            if ["he", "she", "it", "who", "that", "god"].contains(p1) { return true }
            if BigramData.pattern7Kinship.contains(p1) { return true }
            return BigramData.pattern7Nounish.contains(p1) && !p1.hasSuffix("s")
                && (prev.count < 2 || BigramData.pattern7DetNoun.contains(p2))
        case "shell":
            if BigramData.pattern7DetNoun.contains(p1) && p1 != "that" && p1 != "her" { return true }
            if BigramData.pattern7Nounish.contains(p1) { return true }
            if prev.count >= 2, BigramData.pattern7DetNoun.contains(p2),
               BigramData.pattern7Adjish.contains(p1) { return true }
            return ["sea", "egg", "turtle", "oyster", "clam", "nut", "bomb",
                    "artillery", "mortar", "coconut", "snail", "crab",
                    "hermit", "empty", "outer", "hard", "soft"].contains(p1)
        case "hell":
            if let n = next, ["fire", "hole", "bent"].contains(n) { return true }
            if ["in", "to", "from", "of", "into", "through", "the", "this",
                "that", "a", "bloody", "fucking", "goddamn", "damn", "pure",
                "sheer", "living", "what", "go", "went", "raise", "raised",
                "catch", "caught", "as", "imagine", "imagined", "say",
                "said", "see", "saw", "know", "knew"].contains(p1) { return true }
            return prev.suffix(3).contains { ["gave", "give", "gives", "giving", "given"].contains($0) }
        case "wed":
            return BigramData.pattern7Subj.contains(p1)
                || ["to", "will", "would", "shall", "should", "can", "could",
                    "must", "may", "might", "just", "newly", "recently",
                    "are", "is", "was", "were", "be", "been", "am",
                    "get", "got", "gets"].contains(p1)
        case "shed":
            return BigramData.pattern7DetNoun.contains(p1)
                || BigramData.pattern7Subj.contains(p1)
                || ["garden", "tool", "bike", "storage", "wood", "wooden",
                    "old", "little", "small", "big"].contains(p1)
        case "were":
            return prev.suffix(4).contains { pattern7PluralSubject($0) }
        case "well":
            return ["as", "very", "so", "too", "quite", "rather", "pretty",
                    "fairly", "really", "doing", "done", "get", "gets", "got",
                    "feel", "feels", "felt", "look", "looks", "looked",
                    "seem", "seems", "seemed", "is", "was", "are", "were",
                    "be", "been", "am"].contains(p1)
        default:
            return false
        }
    }

    private func pattern7PluralSubject(_ t: String) -> Bool {
        if BigramData.pattern7Nounish.contains(t) { return true }
        if BigramData.pattern7WereSubj.contains(t) { return true }
        return t.hasSuffix("s") && t.count > 2 && !BigramData.pattern7PluralSExcept.contains(t)
    }

    /// Layer L (entry #43): the left-context frames
    /// that decide a living twin before its verb
    /// arrives.
    private func pattern7LFire(fold nf: String, prev: [String], sentenceInitial si: Bool) -> Bool {
        let p1 = prev.last ?? ""
        let sickChain = prev.suffix(3).contains {
            BigramData.pattern7CopulaSick.contains($0) || BigramData.pattern7DegreeSick.contains($0)
        }
        switch nf {
        case "ill":
            return si || (BigramData.pattern7Temporal.contains(p1) && !sickChain)
        case "id":
            return BigramData.pattern7Think.contains(p1)
                || ["and", "but", "so"].contains(p1)
        case "cant":
            return BigramData.pattern7Subj.contains(p1) || si
        case "wont":
            // v0.82i (LABLOG entry #58, item 3):
            // the forward road — wont fires at
            // its own completion unless blocked
            // (pattern7Blocked still covers the
            // copula/determiner frames where the
            // plain noun reading lives: "as is
            // his wont" stays). Priced +1,469
            // rights at no audited cost.
            return true
        case "lets":
            return si || ["so", "now", "ok", "okay", "please", "just",
                          "well", "come", "and", "but"].contains(p1)
        case "shell", "hell", "shed":
            return BigramData.pattern7Think.contains(p1)
        case "wed":
            return si || BigramData.pattern7Think.contains(p1)
        default:
            return false
        }
    }

    /// The shared A/L decision (entry #43): the
    /// A-table fires outright; a B twin fires only
    /// through its L frame, never on a comma-class
    /// completion, never blocked, never in a
    /// Spanish-voting sentence.
    private func pattern7Surface(typed w: String, prev: [String],
                                 sentenceInitial si: Bool,
                                 commaBlocked: Bool) -> String? {
        guard pattern7CapitalisedOK(w) else { return nil }
        guard !pattern7EsDominant(prev) else { return nil }
        let nf = fold(w)
        if let a = BigramData.pattern7A[nf] {
            return patternCapitalise(a, like: w)
        }
        guard let b = BigramData.pattern7B[nf] else { return nil }
        if commaBlocked { return nil }
        if pattern7Blocked(fold: nf, prev: prev, next: nil) { return nil }
        guard pattern7LFire(fold: nf, prev: prev, sentenceInitial: si) else { return nil }
        return patternCapitalise(b, like: w)
    }

    /// Pattern 7's seat in the pattern stage
    /// (entry #43): the comma gate reads the
    /// completion kind the judge threaded through.
    private func patternContractions(prev: [String], typed w: String,
                                     punct: Character?) -> String? {
        let si = pattern7SentenceInitial(marked: contextMarkedTokens(before: w))
        let commaBlocked = punct == "," || punct == ";" || punct == ":"
        return pattern7Surface(typed: w, prev: prev, sentenceInitial: si,
                               commaBlocked: commaBlocked)
    }

    /// Pattern 7's bar seat (entry #43): when the
    /// A/L decision already knows the contraction,
    /// the bar leads with it — the chip and the
    /// space agree. Bar pricing had no comma gate
    /// (no completion kind exists mid-word).
    private func pattern7BarSurface(typed prefix: String) -> String? {
        guard pattern7CapitalisedOK(prefix) else { return nil }
        let nf = fold(prefix)
        guard BigramData.pattern7A[nf] != nil || BigramData.pattern7B[nf] != nil else { return nil }
        if personal.contains(where: { fold($0) == nf }) { return nil }
        if foldedSeeds.contains(nf) { return nil }
        if prefix.count >= 2, prefix == prefix.uppercased() { return nil }
        let prev = contextFoldedTokens(before: localWord)
        let frame = (prev.last ?? "") + "\u{1}" + nf
        if patternBlacklist.contains(frame) { return nil }
        let si = pattern7SentenceInitial(marked: contextMarkedTokens(before: localWord))
        return pattern7Surface(typed: prefix, prev: prev, sentenceInitial: si,
                               commaBlocked: false)
    }

    /// Pattern 7's retro branch (entry #43): at
    /// word N+1's space completion, a group-(b)
    /// previous word is judged with its deciding
    /// verb in hand. Mirrors applyPairJoin's
    /// rewrite; the caller sets pendingUndo over
    /// both words and the frame blacklist key.
    private func pattern7Retro(typed w: String)
        -> (original: String, surface: String, frameKey: String)? {
        guard let prevSurf = previousWord(before: w) else { return nil }
        let nf = fold(prevSurf)
        guard let bSurface = BigramData.pattern7B[nf] else { return nil }
        guard pattern7CapitalisedOK(prevSurf) else { return nil }
        if personal.contains(where: { fold($0) == nf }) { return nil }
        if foldedSeeds.contains(nf) { return nil }
        if prevSurf.count >= 2, prevSurf == prevSurf.uppercased() { return nil }
        // Tokens before the previous word: the
        // context ends with w; peel w, the space,
        // and the previous word off, then tokenise
        // what remains (the context helpers demand
        // the suffix word, so this mirrors their
        // loops over the peeled head).
        guard let ctx = textDocumentProxy.documentContextBeforeInput,
              ctx.hasSuffix(w) else { return nil }
        var head = String(ctx.dropLast(w.count))
        guard head.hasSuffix(" ") else { return nil }
        head = String(head.dropLast())
        guard head.hasSuffix(prevSurf) else { return nil }
        let beforePrev = String(head.dropLast(prevSurf.count))
        let prev = pattern7FoldedTokens(beforePrev)
        let marked = pattern7MarkedTokens(beforePrev)
        let frameKey = (prev.last ?? "") + "\u{1}" + nf
        if patternBlacklist.contains(frameKey) { return nil }
        guard !pattern7EsDominant(prev) else { return nil }
        let si = pattern7SentenceInitial(marked: marked)
        let next = fold(w)
        if pattern7Blocked(fold: nf, prev: prev, next: next) { return nil }
        let bv = BigramData.pattern7BaseVerbs.contains(next)
        let fit = BigramData.pattern7Fit[nf]?.contains(next) ?? false
        let fire: Bool
        switch nf {
        case "ill":
            fire = (bv && !BigramData.pattern7Nounish.contains(next)) || fit
        case "id":
            fire = bv || next == "rather" || fit
        case "cant":
            fire = bv || fit
        case "wont":
            fire = (bv && next != "to") || fit
        case "lets":
            fire = (bv && !["him", "her", "them", "us", "me", "it", "you"].contains(next)) || fit
        case "shell":
            fire = (bv && !BigramData.pattern7Nounish.contains(next)
                    && !BigramData.pattern7ShellCompounds.contains(next)) || fit
        case "hell", "wed":
            fire = bv || fit
        case "shed":
            fire = (bv && !BigramData.pattern7ShedObjects.contains(next)) || fit
        case "were":
            fire = BigramData.pattern7Ing.contains(next)
                || (next == "not" && si) || fit
        case "its":
            fire = ["a", "an", "the", "been"].contains(next)
                || (BigramData.pattern7Ing.contains(next)
                    && !BigramData.pattern7Nounish.contains(next)) || fit
        case "well":
            let p1 = prev.last ?? ""
            fire = !BigramData.pattern7Participles.contains(next) && bv
                && (si || ["and", "but", "so", "then", "now"].contains(p1)) && fit
        default:
            fire = false
        }
        guard fire else { return nil }
        let surface = patternCapitalise(bSurface, like: prevSurf)
        for _ in 0..<(w.count + 1 + prevSurf.count) {
            textDocumentProxy.deleteBackward()
        }
        textDocumentProxy.insertText(surface + " " + w)
        localWord = w
        return (original: prevSurf, surface: surface, frameKey: frameKey)
    }

    /// contextFoldedTokens' loop over an arbitrary
    /// head string (the retro branch peels two
    /// words off the context first).
    private func pattern7FoldedTokens(_ s: String) -> [String] {
        var tokens: [String] = []
        var cur = ""
        for ch in s {
            if ch.isLetter { cur.append(ch) }
            else if !cur.isEmpty { tokens.append(fold(cur)); cur = "" }
        }
        if !cur.isEmpty { tokens.append(fold(cur)) }
        return tokens
    }

    private func pattern7MarkedTokens(_ s: String) -> [String] {
        var tokens: [String] = []
        var cur = ""
        for ch in s {
            if ch.isLetter { cur.append(ch) }
            else {
                if !cur.isEmpty { tokens.append(fold(cur)); cur = "" }
                if ch == "." || ch == "?" || ch == "!" || ch == "¿" {
                    tokens.append(String(ch))
                }
            }
        }
        if !cur.isEmpty { tokens.append(fold(cur)) }
        return tokens
    }

    // MARK: - v0.76i: pattern 8 (LABLOG #49)

    /// PATTERN 8 — interrogative/exclamative tildes,
    /// the estar twins, and (in autoFixDetailed) the
    /// cross-language lock-yield (Corrector Lab
    /// LABLOG entry #49; experiments49f/g/h finals).
    /// Valid plain surfaces whose tilde twin grammar
    /// decides: "¿A que hora…?" -> qué, "ya esta" ->
    /// está, "que frio!" -> ¡Qué frío!. One judge
    /// (p8Decide) serves three roads: the forward
    /// road at the candidate's own completion
    /// (pattern8Forward, inside the pattern stage —
    /// terminator punctuation is its lookahead), the
    /// N+1 retro at later completions
    /// (pattern8Retro, pattern 7's seat — the
    /// candidate is re-judged at each completion
    /// until its lookahead suffices, deferring
    /// rather than guessing), and the retro-?/! at
    /// the closing keystroke (pattern8MarkTilde,
    /// beside mechanism (a)). Bench: A audited
    /// R491,298/W2,200 p.996, B audited
    /// R262,957/W1,769 p.993 (2,254,200 OPUS rows).
    /// Gates: typed lowercase or sentence-initial
    /// capital (capital preserved); My Words and
    /// seeds exempt (Principle #1); undo blacklists
    /// the frame (fold+prev+next-class), never the
    /// word family. Tables ship in BigramData
    /// (p8*); the classer replicates the lab's
    /// next_class with its gerund/infinitive
    /// overrides.

    /// One sentence token for pattern 8's judge:
    /// surface, fold, and grapheme offsets in the
    /// context string it was read from.
    private struct P8Token {
        var surf: String
        var fold: String
        var start: Int
        var end: Int
    }

    private enum P8Verdict { case fire(String), silent, wait }

    /// The judge's window on one candidate.
    private struct P8Ctx {
        var tokens: [P8Token]
        var idx: Int
        var clauseStart: Int
        var openQ: Bool
        var term: Character?
        var terminated: Bool
        var fw: String { tokens[idx].fold }
        var prev1: String? { idx > 0 ? tokens[idx - 1].fold : nil }
        var prev1Surf: String? { idx > 0 ? tokens[idx - 1].surf : nil }
        var prev2: String? { idx > 1 ? tokens[idx - 2].fold : nil }
        var next1: String? { idx + 1 < tokens.count ? tokens[idx + 1].fold : nil }
        var next1Surf: String? { idx + 1 < tokens.count ? tokens[idx + 1].surf : nil }
        var next2: String? { idx + 2 < tokens.count ? tokens[idx + 2].fold : nil }
        var next2Surf: String? { idx + 2 < tokens.count ? tokens[idx + 2].surf : nil }
        var next3: String? { idx + 3 < tokens.count ? tokens[idx + 3].fold : nil }
        var preClause: [String] { tokens[clauseStart..<idx].map { $0.fold } }
        var preSent: [String] { tokens[..<idx].map { $0.fold } }
    }

    /// The current sentence's tokens, read from the
    /// context's end backwards exactly as
    /// retroInsertOpeningMark extracts its sentence
    /// (abbreviations do not split; a sentence
    /// longer than 1000 characters with no boundary
    /// yields no tokens and pattern 8 stays silent).
    /// Clause starts follow the bench's separators
    /// (,;:); openQ records a ¿ standing before
    /// each token.
    private func p8Sentence(_ ctx: String)
        -> (tokens: [P8Token], clauseStart: [Int], openQ: [Bool]) {
        let chars = Array(ctx)
        var start = 0
        var found = chars.count <= 1000
        var i = chars.count - 1
        let floor = max(0, chars.count - 1000)
        while i >= floor {
            let c = chars[i]
            if c == "\n" { start = i + 1; found = true; break }
            if (c == "." || c == "!" || c == "?" || c == "…"),
               i + 1 < chars.count, chars[i + 1] == " " {
                if c == "." && markAbbreviation(chars, dotAt: i) {
                    i -= 1; continue
                }
                start = i + 1; found = true; break
            }
            i -= 1
        }
        guard found else { return ([], [], []) }
        var tokens: [P8Token] = []
        var clauseStart: [Int] = []
        var openQ: [Bool] = []
        var clause = 0
        var qSeen = false
        var j = start
        while j < chars.count {
            let c = chars[j]
            if c.isLetter {
                var surf = ""
                let s = j
                while j < chars.count && chars[j].isLetter {
                    surf.append(chars[j]); j += 1
                }
                tokens.append(P8Token(surf: surf, fold: fold(surf), start: s, end: j))
                clauseStart.append(clause)
                openQ.append(qSeen)
            } else {
                if c == "¿" { qSeen = true }
                if c == "," || c == ";" || c == ":" { clause = tokens.count }
                j += 1
            }
        }
        return (tokens, clauseStart, openQ)
    }

    /// The lab's next_class, order preserved: closed
    /// classes first, then the effective participle
    /// test, strong noun-likes, the effective
    /// subjunctive test, verb folds, noun-likes,
    /// any other ES word (CONTENT), else UNKNOWN.
    private func p8ClassPlain(_ f: String?) -> String {
        guard let f else { return "END" }
        if BigramData.p8Dets.contains(f) { return "DET" }
        if BigramData.p8Preps.contains(f) { return "PREP" }
        if BigramData.p8Prons.contains(f) { return "PRON" }
        if BigramData.p8Advs.contains(f) { return "ADV" }
        if BigramData.p8PartEff.contains(f) { return "PART" }
        if BigramData.p8NounStrong.contains(f) { return "NOUN" }
        if BigramData.p8SubjEff.contains(f) { return "SUBJ" }
        if BigramData.p8VerbAll.contains(f) { return "VERB" }
        if BigramData.p8Nounlike.contains(f) { return "NOUN" }
        if foldedESSet.contains(f) { return "CONTENT" }
        return "UNKNOWN"
    }

    private func p8IsGer(_ f: String?) -> Bool {
        guard let f else { return false }
        if BigramData.p8Ger.contains(f) { return true }
        for c in ["me", "te", "se", "le", "les", "lo", "la", "los", "las", "nos", "os"] {
            if f.hasSuffix(c) && BigramData.p8Ger.contains(String(f.dropLast(c.count))) {
                return true
            }
        }
        return false
    }

    /// next1's class (the bench Row's override: a
    /// gerund reads GER, an infinitive VERB).
    private func p8Class1(_ f: String?) -> String {
        if p8IsGer(f) { return "GER" }
        if let f, BigramData.p8Inf.contains(f) { return "VERB" }
        return p8ClassPlain(f)
    }

    /// next2's class (gerund override only).
    private func p8Class2(_ f: String?) -> String {
        if p8IsGer(f) { return "GER" }
        return p8ClassPlain(f)
    }

    /// The lab's verbish: finite, participle,
    /// subjunctive, gerund or infinitive folds, or
    /// a clitic-carrying stem of one (digale ->
    /// diga).
    private func p8Verbish(_ f: String?) -> Bool {
        guard let f else { return false }
        if BigramData.p8Finite.contains(f) || BigramData.p8Part.contains(f)
            || BigramData.p8Subj2.contains(f) || p8IsGer(f)
            || BigramData.p8Inf.contains(f) {
            return true
        }
        for c in ["me", "te", "se", "le", "les", "lo", "la", "los", "las", "nos", "os"] {
            if f.hasSuffix(c) && f.count > c.count + 2 {
                let stem = String(f.dropLast(c.count))
                if BigramData.p8Finite.contains(stem)
                    || BigramData.p8Subj2.contains(stem)
                    || BigramData.p8VerbAll.contains(stem) {
                    return true
                }
            }
        }
        return false
    }

    private func p8ObjRate(_ f: String?) -> Int? {
        guard let f else { return nil }
        return BigramData.p8ObjRates[f]
    }

    private func p8GenderOf(_ f: String?) -> String {
        guard let f else { return "?" }
        if let g = BigramData.p8Gender[f] { return g }
        if f.hasSuffix("os") || f.hasSuffix("o") { return "m" }
        if f.hasSuffix("as") || f.hasSuffix("a") { return "f" }
        return "?"
    }

    private func p8Capitalised(_ surf: String?) -> Bool {
        surf?.first?.isUppercase == true
    }

    private func p8FrameKey(fw: String, prev1: String?, nclass: String) -> String {
        "p8\u{1}" + fw + "\u{1}" + (prev1 ?? "") + "\u{1}" + nclass
    }

    /// A pattern-8 fire is blocked iff the stage
    /// frame key (prev+fold, what a forward fire's
    /// undo records) or the p8 key (fold+prev+
    /// next-class, what a retro fire's undo
    /// records) stands in the blacklist.
    private func p8Blocked(fw: String, prev1: String?, nextClass: String?) -> Bool {
        if patternBlacklist.contains((prev1 ?? "") + "\u{1}" + fw) { return true }
        let prefix = "p8\u{1}" + fw + "\u{1}" + (prev1 ?? "") + "\u{1}"
        if let nc = nextClass {
            // A forward fire made before its next
            // word existed recorded the NEXT class;
            // its undo must block the retro too.
            return patternBlacklist.contains(prefix + nc)
                || patternBlacklist.contains(prefix + "NEXT")
        }
        return patternBlacklist.contains(where: { $0.hasPrefix(prefix) })
    }

    private func p8ClauseInitial(_ c: P8Ctx) -> Bool {
        let pre = c.preClause
        return pre.count <= 2
            && pre.allSatisfy { BigramData.p8Connect.contains($0) || BigramData.p8Preps.contains($0) }
    }

    private func p8SentInitial(_ c: P8Ctx) -> Bool {
        let pre = c.preSent
        return pre.count <= 2
            && pre.allSatisfy { BigramData.p8Connect.contains($0) || BigramData.p8Preps.contains($0) }
    }

    private func p8PreHasVerb(_ c: P8Ctx, introOk: Bool) -> Bool {
        for p in c.preSent {
            if introOk && BigramData.p8Intro.contains(p) { continue }
            if p8Verbish(p) { return true }
        }
        return false
    }

    /// The subjunctive scan: the first non-clitic
    /// of next1..3 decides; nil = the evidence is
    /// not in yet (defer).
    private func p8SubjScan(_ c: P8Ctx) -> Bool? {
        for t in [c.next1, c.next2, c.next3] {
            guard let t else { return c.terminated ? false : nil }
            if BigramData.p8Clitics.contains(t) { continue }
            return BigramData.p8Subj2.contains(t)
        }
        return false
    }

    /// que+si+verbish: after "si", clitics are
    /// skipped and the first real token decides
    /// (que si lo hizo — hizo is verbish through
    /// the paradigm folds). nil = defer.
    private func p8SiVerbish(_ c: P8Ctx) -> Bool? {
        var k = c.idx + 2
        while k < c.tokens.count {
            let t = c.tokens[k].fold
            if BigramData.p8Clitics.contains(t) { k += 1; continue }
            return p8Verbish(t)
        }
        return c.terminated ? false : nil
    }

    /// A finite verb later in the sentence with no
    /// interrogative between (cuando's temporal-
    /// adjunct block; y/o-coordination exempts).
    private func p8LaterFiniteVerb(_ c: P8Ctx) -> Bool {
        var seenVerb = false
        var k = c.idx + 1
        while k < c.tokens.count {
            let w = c.tokens[k].fold
            if BigramData.p8Interrog[w] != nil { return false }
            if BigramData.p8Finite.contains(w) || BigramData.p8Ser.contains(w) {
                if !seenVerb { seenVerb = true; k += 1; continue }
                let prev = c.tokens[k - 1].fold
                if prev == "y" || prev == "o" || prev == "e" { k += 1; continue }
                return true
            }
            k += 1
        }
        return false
    }

    private func p8AskPrev(_ c: P8Ctx) -> Bool {
        if let p1 = c.prev1, BigramData.p8AskPrev.contains(p1) { return true }
        if c.prev1Surf == "sé" { return true }
        if c.prev2 == "no" && c.prev1 == "se" { return true }
        if c.prev2 == "no",
           let p1 = c.prev1, ["sabes", "sabe", "saben", "sabemos"].contains(p1) {
            return true
        }
        return false
    }

    /// The pattern-8 judge. Returns the accented
    /// surface (lowercase; callers capitalise),
    /// silence, or defer — the lookahead this
    /// candidate needs has not been typed yet.
    private func p8Decide(_ idx: Int, tokens: [P8Token], clauseStart: [Int],
                          openQ: [Bool], term: Character?, terminated: Bool) -> P8Verdict {
        let tok = tokens[idx]
        let fw = tok.fold
        let estar = BigramData.p8Estar[fw]
        guard estar != nil || BigramData.p8Interrog[fw] != nil else { return .silent }
        let c = P8Ctx(tokens: tokens, idx: idx, clauseStart: clauseStart[idx],
                      openQ: openQ[idx], term: term, terminated: terminated)
        // Capital gate: lowercase, or a capital at
        // the sentence's first word.
        if tok.surf != fw {
            let cap = fw.prefix(1).uppercased() + fw.dropFirst()
            guard tok.surf == cap && c.preSent.isEmpty else { return .silent }
        }
        if personal.contains(where: { fold($0) == fw }) { return .silent }
        if foldedSeeds.contains(fw) { return .silent }
        let nclass = p8Class1(c.next1)
        if p8Blocked(fw: fw, prev1: c.prev1,
                     nextClass: (c.next1 != nil || terminated) ? nclass : nil) {
            return .silent
        }
        if let estar { return p8EstarDecide(c, accented: estar) }
        return p8InterrogDecide(c, accented: BigramData.p8Interrog[fw]!)
    }

    /// Part B — the estar twins by next-token
    /// class (b_v4: b_v3 plus the three 49h
    /// blocks). Decided at N+1; branches that read
    /// next2 defer until it exists.
    private func p8EstarDecide(_ c: P8Ctx, accented: String) -> P8Verdict {
        let fw = c.fw
        let nclass = p8Class1(c.next1)
        let n2class = p8Class2(c.next2)
        let leftStrong = (c.prev1.map { BigramData.p8StrongLeft.contains($0) } ?? false)
            || c.prev1Surf == "él"
        let prevVerb = p8Verbish(c.prev1)
            && !(c.prev1.map { ["que", "se", "me", "te", "le", "lo", "ya", "no", "si", "y", "como", "donde"].contains($0) } ?? false)
        if fw == "este" {
            let licensed = (c.prev1.map { BigramData.p8EsteLeft.contains($0) } ?? false)
                || c.prev1Surf == "él"
            if !licensed { return .silent }
        }
        guard c.next1 != nil || c.terminated else { return .wait }
        // 49h blocks.
        let pv49h = p8Verbish(c.prev1)
            && !(c.prev1.map { ["ya", "no", "si", "como", "donde", "que"].contains($0) } ?? false)
        if nclass == "PART" && pv49h { return .silent }
        if nclass == "UNKNOWN",
           let p1 = c.prev1, BigramData.p8Preps.contains(p1) {
            return .silent
        }
        if nclass == "PREP" && c.next1 == "de" {
            if let n2 = c.next2 {
                if BigramData.p8LocDe.contains(n2) { return .silent }
            } else if !c.terminated {
                return .wait
            }
        }
        switch nclass {
        case "DET":
            return .fire(accented)
        case "NOUN":
            let g = p8GenderOf(c.next1)
            let dem = fw == "este" ? "m" : "f"
            if g != "?" && g != dem { return .fire(accented) }
            if let n1 = c.next1, BigramData.p8AdjWords.contains(n1),
               (leftStrong || c.prev1 == nil), !prevVerb {
                if c.next2 == nil && !c.terminated { return .wait }
                if ["END", "PREP", "ADV", "PART"].contains(n2class) {
                    return .fire(accented)
                }
            }
            return .silent
        case "CONTENT":
            if c.next2 == nil && !c.terminated { return .wait }
            return (n2class != "NOUN" && !prevVerb) ? .fire(accented) : .silent
        case "PART":
            if c.next2 == nil && !c.terminated { return .wait }
            return (n2class != "VERB" && n2class != "GER") ? .fire(accented) : .silent
        case "ADV":
            return (c.next1.map { !BigramData.p8TimeNouns.contains($0) } ?? false)
                ? .fire(accented) : .silent
        case "PREP", "GER":
            return .fire(accented)
        case "VERB":
            return (c.next1.map { BigramData.p8VerbAdj.contains($0) } ?? false)
                ? .fire(accented) : .silent
        case "UNKNOWN":
            return (fw != "este" && !prevVerb) ? .fire(accented) : .silent
        case "PRON":
            if (c.next1.map { BigramData.p8SubjPron.contains($0) } ?? false)
                || c.next1Surf == "él" {
                return .fire(accented)
            }
            if c.next2 == nil && !c.terminated { return .wait }
            return n2class == "GER" ? .fire(accented) : .silent
        case "END":
            if fw == "este" { return .silent }
            if c.prev1Surf == "él" { return .fire(accented) }
            if let p1 = c.prev1, BigramData.p8StrongLeft.contains(p1) {
                return .fire(accented)
            }
            if c.prev1 == nil && c.term == "!" { return .fire(accented) }
            if fw == "estas" && c.prev2 == "que" { return .fire(accented) }
            return .silent
        default:
            return .silent
        }
    }

    /// Part A — the interrogative roads. At a
    /// terminator the whole clause is evidence;
    /// mid-sentence, the forward (¿ present),
    /// por+que and indirect roads run with
    /// deferral where their lookahead is missing.
    private func p8InterrogDecide(_ c: P8Ctx, accented: String) -> P8Verdict {
        if c.term == "?" {
            let v = p8A1(c, needTerm: true, accented: accented)
            if case .fire = v { return v }
            let v2 = p8A2b(c, accented: accented)
            if case .fire = v2 { return v2 }
            return p8A2(c, accented: accented)
        }
        if c.term == "!" { return p8A3(c, accented: accented) }
        if c.term == "." {
            if c.openQ {
                let v = p8A1(c, needTerm: false, accented: accented)
                if case .fire = v { return v }
            }
            let v2 = p8A2b(c, accented: accented)
            if case .fire = v2 { return v2 }
            return p8A2(c, accented: accented)
        }
        var deferred = false
        if c.openQ {
            let v = p8A1(c, needTerm: false, accented: accented)
            if case .fire = v { return v }
            if case .wait = v { deferred = true }
        }
        let v2 = p8A2b(c, accented: accented)
        if case .fire = v2 { return v2 }
        if case .wait = v2 { deferred = true }
        let v3 = p8A2(c, accented: accented)
        if case .fire = v3 { return v3 }
        if case .wait = v3 { deferred = true }
        return deferred ? .wait : .silent
    }

    /// A1 — the clause-initial frame (retro-? with
    /// needTerm, forward without). Audited .996.
    private func p8A1(_ c: P8Ctx, needTerm: Bool, accented: String) -> P8Verdict {
        if needTerm && c.term != "?" { return .silent }
        let fw = c.fw
        if fw == "que" || fw == "como" || fw == "cuando" {
            if !p8SentInitial(c) {
                let ok = p8ClauseInitial(c) && c.preSent.count <= 2
                    && !p8PreHasVerb(c, introOk: false)
                    && !c.preSent.contains(where: { BigramData.p8Prons.contains($0) })
                if !ok { return .silent }
            }
        } else {
            if !p8ClauseInitial(c) { return .silent }
            if !p8SentInitial(c) && p8PreHasVerb(c, introOk: false) {
                return .silent
            }
        }
        if fw == "que" || fw == "cuando" {
            switch p8SubjScan(c) {
            case .some(true): return .silent
            case .none: return .wait
            case .some(false): break
            }
        }
        if fw == "que" && c.next1 == "si" {
            switch p8SiVerbish(c) {
            case .some(true): return .silent
            case .none: return .wait
            case .some(false): break
            }
        }
        let nclass = p8Class1(c.next1)
        let n2class = p8Class2(c.next2)
        if fw == "que" && nclass == "DET" && n2class == "NOUN" {
            if p8Capitalised(c.next2Surf) { return .silent }
            guard let v = c.next3 else { return c.terminated ? .silent : .wait }
            if p8ClassPlain(v) == "PART" { return .silent }
            guard let r = p8ObjRate(v) else { return .silent }
            if r < 300 { return .silent }
        }
        if fw == "cuando" {
            if nclass == "DET" && n2class == "NOUN" {
                if let v = c.next3 {
                    let cl = p8ClassPlain(v)
                    if cl == "VERB" || cl == "GER" { return .silent }
                } else if !c.terminated {
                    return .wait
                }
            }
            if !c.terminated { return .wait }
            if p8LaterFiniteVerb(c) { return .silent }
        }
        if fw == "cuanto" && c.prev1 == "en" {
            switch p8SubjScan(c) {
            case .some(true): return .silent
            case .none: return .wait
            case .some(false): break
            }
        }
        if fw == "como" {
            if c.next1 == nil && !c.terminated { return .wait }
            if nclass == "PREP" { return .silent }
            if p8Capitalised(c.next1Surf) { return .silent }
        }
        return .fire(accented)
    }

    /// A2 — indirect questions behind ask-verbs
    /// (cuando dropped, .660). Audited .994.
    private func p8A2(_ c: P8Ctx, accented: String) -> P8Verdict {
        let fw = c.fw
        if fw == "cuando" { return .silent }
        guard p8AskPrev(c) else { return .silent }
        if fw == "que" {
            guard let n1 = c.next1 else {
                return c.terminated ? .fire(accented) : .wait
            }
            switch p8Class1(n1) {
            case "PART":
                return .fire(accented)
            case "NOUN":
                if p8Capitalised(c.next1Surf) { return .silent }
                // v0.77i (LABLOG entry #53): the
                // NOUN road also blocks on the
                // irregular-finite set (a finite
                // verb wearing a noun's class).
                if BigramData.p8Finite.contains(n1)
                    || BigramData.seIrregFinite.contains(n1) { return .silent }
                return BigramData.p8EsRank30k.contains(n1) ? .fire(accented) : .silent
            case "VERB":
                if BigramData.p8Copula.contains(n1) { return .silent }
                guard let r = p8ObjRate(n1) else { return .silent }
                if c.next2 == nil {
                    return c.terminated ? (r >= 150 ? .fire(accented) : .silent) : .wait
                }
                // v0.77i (LABLOG entry #53): an
                // object pronoun after the verb
                // ("sé que necesitas esto") reads
                // relative — silent.
                if let n2 = c.next2, BigramData.seObjProns.contains(n2) { return .silent }
                return (r >= 300 && ["PREP", "ADV", "PRON"].contains(p8Class2(c.next2)))
                    ? .fire(accented) : .silent
            default:
                return .silent
            }
        }
        if fw == "como" {
            if p8Capitalised(c.next1Surf) { return .silent }
            guard c.next1 != nil else {
                return c.terminated ? .fire(accented) : .wait
            }
            return ["VERB", "GER", "PRON", "END", "CONTENT"].contains(p8Class1(c.next1))
                ? .fire(accented) : .silent
        }
        return .fire(accented)
    }

    /// A2b — por+que (purpose por-que+subjunctive
    /// blocked by the scan). Audited 1.000.
    private func p8A2b(_ c: P8Ctx, accented: String) -> P8Verdict {
        guard c.fw == "que" && c.prev1 == "por" else { return .silent }
        switch p8SubjScan(c) {
        case .some(true): return .silent
        case .none: return .wait
        case .some(false): break
        }
        if (c.prev2.map { BigramData.p8AskPrev.contains($0) } ?? false)
            || c.prev2 == "se" || c.term == "?" || p8ClauseInitial(c) {
            return .fire(accented)
        }
        return .silent
    }

    /// A3 — exclamative tildes at the ! keystroke
    /// (the "que frio!" fix). Audited .982.
    private func p8A3(_ c: P8Ctx, accented: String) -> P8Verdict {
        guard p8ClauseInitial(c) else { return .silent }
        if !p8SentInitial(c) && p8PreHasVerb(c, introOk: true) {
            return .silent
        }
        let fw = c.fw
        let nclass = p8Class1(c.next1)
        if fw == "que" {
            if c.prev1 == "para" { return .silent }
            if ["NOUN", "CONTENT", "PART", "END"].contains(nclass) {
                if nclass == "NOUN" {
                    if p8Capitalised(c.next1Surf) { return .silent }
                    if let n1 = c.next1, BigramData.p8Finite.contains(n1),
                       ["VERB", "GER"].contains(p8Class2(c.next2)) {
                        return .silent
                    }
                }
                return .fire(accented)
            }
            if let n1 = c.next1, ["tal", "bien", "mal"].contains(n1) {
                return .fire(accented)
            }
            return .silent
        }
        if fw == "como" {
            if p8Capitalised(c.next1Surf) { return .silent }
            return ["VERB", "GER", "PRON", "END", "CONTENT"].contains(nclass)
                ? .fire(accented) : .silent
        }
        if ["cuanto", "cuanta", "cuantos", "cuantas"].contains(fw) {
            if let n1 = c.next1, n1 == "mas" || n1 == "menos" {
                return .silent
            }
            if c.prev1 == "en" { return .silent }
            return ["NOUN", "PRON", "VERB", "GER", "CONTENT", "END"].contains(nclass)
                ? .fire(accented) : .silent
        }
        if fw == "quien" {
            if let n1 = c.next1, n1 == "sea" || n1 == "mas" {
                return .silent
            }
            return ["VERB", "GER", "DET", "PRON", "END", "ADV"].contains(nclass)
                ? .fire(accented) : .silent
        }
        return .silent
    }

    /// The forward road: pattern 8 judging the
    /// just-completed word inside the pattern
    /// stage. Terminator punctuation is the
    /// lookahead (ya esta! fires here); anything
    /// needing the next word defers to the retro.
    private func pattern8Forward(prev: [String], typed w: String,
                                 punct: Character?) -> String? {
        p8StashedFrameKey = nil
        let fw = fold(w)
        guard BigramData.p8Estar[fw] != nil || BigramData.p8Interrog[fw] != nil
        else { return nil }
        guard let ctx = textDocumentProxy.documentContextBeforeInput,
              ctx.hasSuffix(w) else { return nil }
        let (tokens, clauseStarts, openQs) = p8Sentence(ctx)
        guard let last = tokens.last, last.surf == w else { return nil }
        let term: Character? = (punct == "?" || punct == "!" || punct == ".") ? punct : nil
        let verdict = p8Decide(tokens.count - 1, tokens: tokens,
                               clauseStart: clauseStarts, openQ: openQs,
                               term: term, terminated: term != nil)
        guard case .fire(let acc) = verdict else { return nil }
        let nclass = p8Class1(nil)
        p8StashedFrameKey = p8FrameKey(fw: fw, prev1: prev.last,
                                       nclass: term != nil ? nclass : "NEXT")
        return patternCapitalise(acc, like: w)
    }

    /// The N+1 retro: at each completion, the
    /// sentence's first undecided pattern-8
    /// candidate is re-judged with the lookahead
    /// now typed; a fire rewrites it in place
    /// (pattern 7's rewrite, generalised to a
    /// candidate more than one word back). Runs
    /// on space and punctuation completions alike
    /// — the deciding word may end the sentence.
    private func pattern8Retro(typed w: String, punct: Character?)
        -> (original: String, corrected: String, frameKey: String,
            diaryTyped: String, diaryFinal: String, prevIsCandidate: Bool)? {
        guard let ctx = textDocumentProxy.documentContextBeforeInput,
              ctx.hasSuffix(w) else { return nil }
        let (tokens, clauseStarts, openQs) = p8Sentence(ctx)
        guard tokens.count >= 2, tokens.last?.surf == w else { return nil }
        let term: Character? = (punct == "?" || punct == "!" || punct == ".") ? punct : nil
        for i in 0..<(tokens.count - 1) {
            let verdict = p8Decide(i, tokens: tokens, clauseStart: clauseStarts,
                                   openQ: openQs, term: term, terminated: term != nil)
            switch verdict {
            case .wait:
                return nil
            case .silent:
                continue
            case .fire(let acc):
                let tok = tokens[i]
                let surface = patternCapitalise(acc, like: tok.surf)
                let chars = Array(ctx)
                let suffix = String(chars[tok.end...])
                for _ in 0..<(chars.count - tok.start) {
                    textDocumentProxy.deleteBackward()
                }
                textDocumentProxy.insertText(surface + suffix)
                localWord = w
                let nclass = p8Class1(tokens[i + 1].fold)
                return (original: tok.surf + suffix,
                        corrected: surface + suffix,
                        frameKey: p8FrameKey(fw: tok.fold,
                                             prev1: i > 0 ? tokens[i - 1].fold : nil,
                                             nclass: nclass),
                        diaryTyped: tok.surf, diaryFinal: surface,
                        prevIsCandidate: i == tokens.count - 2)
            }
        }
        return nil
    }

    // MARK: - v0.77i: pattern 9 (porque) + pattern 10 (sé)

    /// v0.77i (LABLOG entry #51): pattern 9, the
    /// porque family — experiments51m's finals
    /// ported road for road. One judge over the
    /// pattern-8 sentence tokens: SPLIT
    /// (porque -> por qué), JOIN (por que ->
    /// porque), NOUN (porque -> porqué),
    /// NOUN-JOIN (por que -> porqué), S4
    /// (porqué -> por qué) and S4b (porqué ->
    /// porque). Scans that read the next words
    /// return nil while the evidence is not in
    /// (the retro re-judges); terminated
    /// readings decide on what stands.
    private struct P9Ctx {
        var tokens: [P8Token]
        var idx: Int
        var span: Int
        var clauseStart: Int
        var openQ: Bool
        var term: Character?
        var terminated: Bool
        var fw: String { tokens[idx].fold }
        var prev1: String? { idx > 0 ? tokens[idx - 1].fold : nil }
        var prev1Surf: String? { idx > 0 ? tokens[idx - 1].surf.lowercased() : nil }
        var prev2: String? { idx > 1 ? tokens[idx - 2].fold : nil }
        var prev3: String? { idx > 2 ? tokens[idx - 3].fold : nil }
        var next1: String? { idx + span < tokens.count ? tokens[idx + span].fold : nil }
        var next2: String? { idx + span + 1 < tokens.count ? tokens[idx + span + 1].fold : nil }
        var next3: String? { idx + span + 2 < tokens.count ? tokens[idx + span + 2].fold : nil }
        var preClause: [String] { tokens[clauseStart..<idx].map { $0.fold } }
        var preSent: [String] { tokens[..<idx].map { $0.fold } }
    }

    private enum P9Verdict { case fire(String), silent, wait }

    private func p9FrameKey(fw: String, prev1: String?, nclass: String) -> String {
        "p9\u{1}" + fw + "\u{1}" + (prev1 ?? "") + "\u{1}" + nclass
    }

    private func p9Blocked(fw: String, prev1: String?, nextClass: String?) -> Bool {
        if patternBlacklist.contains((prev1 ?? "") + "\u{1}" + fw) { return true }
        let prefix = "p9\u{1}" + fw + "\u{1}" + (prev1 ?? "") + "\u{1}"
        if let nc = nextClass {
            return patternBlacklist.contains(prefix + nc)
                || patternBlacklist.contains(prefix + "NEXT")
        }
        return patternBlacklist.contains(where: { $0.hasPrefix(prefix) })
    }

    private func p9IsAskWord(_ p: String) -> Bool {
        if BigramData.p9Saber.contains(p) || BigramData.p9Decir.contains(p) { return true }
        return BigramData.p9AskStems.contains(where: { p.hasPrefix($0) })
    }

    private func p9VerbEvidence(_ t: String) -> Bool {
        if BigramData.p8Clitics.contains(t) || BigramData.p9Func.contains(t) { return false }
        return BigramData.p8VerbAll.contains(t) || BigramData.p9IrregFinite.contains(t)
    }

    private func p9ClauseInitial(_ c: P9Ctx) -> Bool {
        let pre = c.preClause
        return pre.count <= 2 && pre.allSatisfy {
            BigramData.p8Connect.contains($0) || BigramData.p8Preps.contains($0)
                || BigramData.p9SubjPron.contains($0)
        }
    }

    private func p9ClauseHasVerb(_ c: P9Ctx) -> Bool {
        c.preClause.contains(where: { p9VerbEvidence($0) })
    }

    private func p9IsInfinitive(_ t: String?) -> Bool? {
        guard let t else { return nil }
        var base = t
        for suf in ["me", "te", "se", "nos", "le", "les", "lo", "la", "los", "las"] {
            if base.hasSuffix(suf) && base.count > suf.count + 2 {
                base = String(base.dropLast(suf.count))
                break
            }
        }
        guard base.hasSuffix("ar") || base.hasSuffix("er") || base.hasSuffix("ir")
        else { return false }
        return foldedESSet.contains(base) || ["ser", "ir", "ver", "dar"].contains(base)
    }

    /// nil = the evidence is not in yet.
    private func p9SubjScan(_ c: P9Ctx) -> Bool? {
        for t in [c.next1, c.next2, c.next3] {
            guard let t else { return c.terminated ? false : nil }
            if BigramData.p8Clitics.contains(t) { continue }
            if BigramData.p9Func.contains(t) { return false }
            if p9IsInfinitive(t) == true { return false }
            return (BigramData.p8Subj2.contains(t) || BigramData.p9IrregSubj.contains(t))
                && !BigramData.p8Finite.contains(t)
        }
        return false
    }

    private func p9FiniteScan(_ c: P9Ctx) -> Bool? {
        for t in [c.next1, c.next2, c.next3] {
            guard let t else { return c.terminated ? false : nil }
            if BigramData.p8Clitics.contains(t) { continue }
            let subj = (BigramData.p8Subj2.contains(t) || BigramData.p9IrregSubj.contains(t))
                && !BigramData.p8Finite.contains(t)
            return p9VerbEvidence(t) && !subj
        }
        return false
    }

    private func p9LaterInterrog(_ c: P9Ctx) -> Bool {
        guard c.idx + c.span < c.tokens.count else { return false }
        let tail = c.tokens[(c.idx + c.span)...].map { $0.surf.lowercased() }
        if tail.contains(where: { BigramData.p9InterrogSurf.contains($0) }) { return true }
        if tail.count > 1 {
            for i in 0..<(tail.count - 1) where tail[i] == "por" && tail[i + 1] == "qué" {
                return true
            }
        }
        return false
    }

    private func p9EarlierInterrog(_ c: P9Ctx) -> Bool {
        c.preSent.contains(where: { BigramData.p8Interrog[$0] != nil })
    }

    private func p9AskIndirect(_ c: P9Ctx) -> Bool {
        if c.prev2 == "lo" && c.prev1 == "se" { return false }
        if c.prev1Surf == "sé" { return true }
        if c.prev1 == "se" && c.prev2 == "no" { return true }
        let pre = c.preClause
        if pre.contains(where: { p9IsAskWord($0) }) {
            let others = pre.filter {
                p9VerbEvidence($0) && !p9IsAskWord($0) && !BigramData.p9Chain.contains($0)
            }
            if others.isEmpty { return true }
        }
        if c.prev1 == "de", let p2 = c.prev2, ["idea", "nocion", "razon"].contains(p2) {
            return true
        }
        return false
    }

    /// nil = a next-word road is undecided.
    private func p9AskStemBlock(_ c: P9Ctx) -> Bool? {
        if c.preClause.contains(where: { p9IsAskWord($0) }) { return true }
        if c.prev1Surf == "sé" { return true }
        if c.prev1 == "se" && c.prev2 == "no" { return true }
        let neg3 = c.preSent.suffix(3)
        if let p1 = c.prev1, ["veo", "ves", "ve", "ven"].contains(p1),
           neg3.contains(where: { ["no", "tampoco", "nunca", "jamas"].contains($0) }) {
            return true
        }
        if let p1 = c.prev1, BigramData.p9ContarClitic.contains(p1) { return true }
        if let p1 = c.prev1, BigramData.p9Tener.contains(p1), neg3.contains("no") { return true }
        if let p1 = c.prev1, BigramData.p9Importa.contains(p1),
           neg3.contains(where: { ["no", "tampoco", "nunca"].contains($0) }) {
            return true
        }
        if let p1 = c.prev1,
           ["crea", "creas", "creo", "crees", "cree", "crean", "creer", "creia"].contains(p1),
           neg3.contains("no") {
            return true
        }
        if c.prev1 == "a" { return true }
        if c.prev1 == "ver" && c.prev2 == "a" { return true }
        if let ps = c.prev1Surf, BigramData.p9DetStrict.contains(ps) { return true }
        // The two infinitive roads read next1;
        // while it is missing they stay undecided
        // but the prev-only roads below still
        // speak (the lab's fall-through).
        var undecided = false
        if let p1 = c.prev1, BigramData.p9Tener.contains(p1) {
            if p9IsInfinitive(c.next1) == true { return true }
            if c.next1 == nil && !c.terminated { undecided = true }
        }
        if let p1 = c.prev1, ["digo", "dices", "dice", "dicen", "decimos"].contains(p1),
           let p2 = c.prev2,
           ["tu", "usted", "yo", "el", "ella", "ustedes", "nosotros", "ellos", "ellas",
            "me", "te", "nos", "le", "les"].contains(p2) {
            return true
        }
        if let p1 = c.prev1, ["veo", "ves", "ve", "ven", "vemos"].contains(p1),
           !(c.prev2.map { ["lo", "la", "los", "las"].contains($0) } ?? false) {
            return true
        }
        if let p1 = c.prev1, p1 == "algo" || p1 == "nada" {
            if p9IsInfinitive(c.next1) == true { return true }
            if c.next1 == nil && !c.terminated { undecided = true }
        }
        if let p1 = c.prev1,
           ["conte", "conto", "contaron", "contaba", "contaban", "contando"].contains(p1) {
            return true
        }
        if p9IsInfinitive(c.prev1) == true,
           c.preClause.contains(where: {
               $0.hasPrefix("hac") || ["hecho", "hice", "hizo", "hicieron",
                                        "hago", "hace", "hacen"].contains($0)
           }) {
            return true
        }
        return undecided ? nil : false
    }

    private func p9A2bFrame(_ c: P9Ctx) -> Bool? {
        guard let subj = p9SubjScan(c) else { return nil }
        if subj { return false }
        guard let block = p9AskStemBlock(c) else { return nil }
        if block { return true }
        if c.term == "?" || p9ClauseInitial(c) { return true }
        if c.prev1 == "de" { return true }
        if let p1 = c.prev1, ["es", "era", "fue", "seria"].contains(p1) { return true }
        if c.prev1Surf == "el", let p2 = c.prev2,
           ["es", "era", "fue", "seria"].contains(p2) {
            return true
        }
        if c.prev1 == "hay" {
            guard let inf = p9IsInfinitive(c.next1) else { return c.terminated ? false : nil }
            if inf { return true }
        }
        return false
    }

    /// nil = undecided (the TENER road reads next1).
    private func p9NounFrame(_ c: P9Ctx) -> Bool? {
        if let ps = c.prev1Surf, BigramData.p9DetStrict.contains(ps) { return true }
        if c.prev1 == "hay" { return true }
        if let p1 = c.prev1, BigramData.p9Tener.contains(p1) {
            if c.next1 == nil {
                // "no tiene porque" (sentence over):
                // the modal reading wins — not a noun.
                if !c.terminated { return nil }
                return !c.preSent.suffix(3).contains("no")
            }
            if p9IsInfinitive(c.next1) == false { return true }
        }
        return false
    }

    private func p9SplitFire(_ c: P9Ctx) -> P9Verdict {
        guard let subj = p9SubjScan(c) else { return .wait }
        if subj { return .silent }
        if c.next1 == nil && !c.terminated { return .wait }
        if c.next1 == "si" { return .silent }
        if let p1 = c.prev1, BigramData.p9Interj.contains(p1) { return .silent }
        if p9LaterInterrog(c) { return .silent }
        if c.term == "?" && p9ClauseInitial(c) { return .fire("por qué") }
        if c.openQ && p9ClauseInitial(c) { return .fire("por qué") }
        if c.term == "?", let p1 = c.prev1, p1 == "y" || p1 == "o",
           p9EarlierInterrog(c) {
            return .fire("por qué")
        }
        if let p1 = c.prev1, BigramData.p9Tener.contains(p1) {
            if p9IsInfinitive(c.next1) == true { return .fire("por qué") }
            if c.next1 == nil && c.preSent.suffix(3).contains("no") { return .fire("por qué") }
        }
        if c.prev1 == "hay" && p9IsInfinitive(c.next1) == true { return .fire("por qué") }
        if let p1 = c.prev1, ["veo", "ves", "ve", "ven"].contains(p1),
           c.preSent.suffix(3).contains(where: { ["no", "tampoco", "nunca", "jamas"].contains($0) }) {
            return .fire("por qué")
        }
        if p9AskIndirect(c) { return .fire("por qué") }
        return .silent
    }

    private func p9JoinFire(_ c: P9Ctx) -> P9Verdict {
        if p9ClauseInitial(c) { return .silent }
        guard let a2b = p9A2bFrame(c) else { return .wait }
        if a2b { return .silent }
        if !p9ClauseHasVerb(c) { return .silent }
        if let p1 = c.prev1, BigramData.p8Nounlike.contains(p1),
           let p2 = c.prev2,
           ["la", "el", "una", "un", "esta", "esa", "su", "mi", "tu", "cada",
            "otra", "otro", "ninguna", "ningun"].contains(p2) {
            return .silent
        }
        if let p1 = c.prev1, BigramData.p8Nounlike.contains(p1) {
            for t in [c.next1, c.next2, c.next3] {
                guard let t else { break }
                if BigramData.p8Clitics.contains(t) { continue }
                if BigramData.p8Subj2.contains(t) || BigramData.p9IrregSubj.contains(t) {
                    return .silent
                }
                break
            }
        }
        guard let fin = p9FiniteScan(c), let subj = p9SubjScan(c) else { return .wait }
        return (fin && !subj) ? .fire("porque") : .silent
    }

    private func p9S4Fire(_ c: P9Ctx) -> P9Verdict {
        guard let noun = p9NounFrame(c) else { return .wait }
        if noun { return .silent }
        guard let subj = p9SubjScan(c) else { return .wait }
        if subj { return .silent }
        if c.next1 == nil && !c.terminated { return .wait }
        if c.prev1 == "de" { return .fire("por qué") }
        guard let block = p9AskStemBlock(c) else { return .wait }
        if block { return .fire("por qué") }
        if let p1 = c.prev1, BigramData.p9Tener.contains(p1),
           p9IsInfinitive(c.next1) == true {
            return .fire("por qué")
        }
        if c.prev1 == "hay" && p9IsInfinitive(c.next1) == true { return .fire("por qué") }
        if (c.term == "?" && p9ClauseInitial(c)) || (c.openQ && p9ClauseInitial(c))
            || p9AskIndirect(c) {
            return .fire("por qué")
        }
        return .silent
    }

    private func p9S4bFire(_ c: P9Ctx) -> P9Verdict {
        guard let noun = p9NounFrame(c) else { return .wait }
        if noun { return .silent }
        switch p9S4Fire(c) {
        case .fire: return .silent
        case .wait: return .wait
        case .silent: break
        }
        if c.prev1 == "de" { return .silent }
        if p9ClauseHasVerb(c) { return .fire("porque") }
        // The clause-initial road waits for the
        // terminator: "porqué no vienes?" is S4's
        // until the ? lands.
        if p9ClauseInitial(c) { return c.terminated ? .fire("porque") : .wait }
        return .silent
    }

    /// The pattern-9 judge for one candidate.
    /// Candidate shapes: porque (span 1), porqué
    /// (span 1), por+que (span 2, plain que).
    private func p9Decide(_ idx: Int, tokens: [P8Token], clauseStart: [Int],
                          openQ: [Bool], term: Character?, terminated: Bool) -> P9Verdict {
        let tok = tokens[idx]
        let low = tok.surf.lowercased()
        var span = 1
        if tok.fold == "por", idx + 1 < tokens.count,
           tokens[idx + 1].fold == "que",
           tokens[idx + 1].surf.lowercased() == "que" {
            span = 2
        } else if !(tok.fold == "porque" && (low == "porque" || low == "porqué")) {
            return .silent
        }
        let c = P9Ctx(tokens: tokens, idx: idx, span: span,
                      clauseStart: clauseStart[idx], openQ: openQ[idx],
                      term: term, terminated: terminated)
        // Capital gate: lowercase, or a capital at
        // the sentence's first word.
        if tok.surf != low {
            let cap = low.prefix(1).uppercased() + low.dropFirst()
            guard tok.surf == cap && c.preSent.isEmpty else { return .silent }
        }
        if personal.contains(where: { fold($0) == tok.fold }) { return .silent }
        if foldedSeeds.contains(tok.fold) { return .silent }
        let nclass = p8Class1(c.next1)
        if p9Blocked(fw: tok.fold, prev1: c.prev1,
                     nextClass: (c.next1 != nil || terminated) ? nclass : nil) {
            return .silent
        }
        if span == 2 {
            // NOUN-JOIN first: the determiner frame
            // is decisive at the que completion.
            if let ps = c.prev1Surf, BigramData.p9DetStrict.contains(ps) {
                return .fire("porqué")
            }
            return p9JoinFire(c)
        }
        if low == "porqué" {
            switch p9S4Fire(c) {
            case .fire(let r): return .fire(r)
            case .wait: return .wait
            case .silent: return p9S4bFire(c)
            }
        }
        // porque: the noun frame first (its
        // determiner/tener roads are decisive),
        // then SPLIT.
        guard let noun = p9NounFrame(c) else { return .wait }
        if noun { return .fire("porqué") }
        return p9SplitFire(c)
    }

    private var p9StashedFrameKey: String? = nil

    /// Pattern 9's forward road: porque/porqué
    /// decidable at their own completion (the
    /// noun frame's determiner road, S4's de
    /// road, S4b's verb road, terminator
    /// readings); the rest defers to the retro.
    private func pattern9Forward(prev: [String], typed w: String,
                                 punct: Character?) -> String? {
        p9StashedFrameKey = nil
        let fw = fold(w)
        guard fw == "porque" else { return nil }
        guard let ctx = textDocumentProxy.documentContextBeforeInput,
              ctx.hasSuffix(w) else { return nil }
        let (tokens, clauseStarts, openQs) = p8Sentence(ctx)
        guard let last = tokens.last, last.surf == w else { return nil }
        let term: Character? = (punct == "?" || punct == "!" || punct == ".") ? punct : nil
        let verdict = p9Decide(tokens.count - 1, tokens: tokens,
                               clauseStart: clauseStarts, openQ: openQs,
                               term: term, terminated: term != nil)
        guard case .fire(let repl) = verdict else { return nil }
        p9StashedFrameKey = p9FrameKey(fw: fw, prev1: prev.last,
                                       nclass: term != nil ? p8Class1(nil) : "NEXT")
        return patternCapitalise(repl, like: w)
    }

    /// Pattern 9's retro: the sentence's first
    /// undecided porque-family candidate
    /// re-judged with the lookahead now typed.
    /// JOIN lands here (pattern 7's seat, after
    /// pattern 8's A2b has had its say — a fired
    /// qué leaves no plain que to join).
    private func pattern9Retro(typed w: String, punct: Character?, terminated: Bool = false)
        -> (original: String, corrected: String, frameKey: String,
            diaryTyped: String, diaryFinal: String, prevIsCandidate: Bool,
            joined: Bool)? {
        guard let ctx = textDocumentProxy.documentContextBeforeInput,
              ctx.hasSuffix(w) else { return nil }
        let (tokens, clauseStarts, openQs) = p8Sentence(ctx)
        guard tokens.count >= 2, tokens.last?.surf == w else { return nil }
        let term: Character? = terminated ? "."
            : (punct == "?" || punct == "!" || punct == ".") ? punct : nil
        for i in 0..<(tokens.count - 1) {
            let verdict = p9Decide(i, tokens: tokens, clauseStart: clauseStarts,
                                   openQ: openQs, term: term,
                                   terminated: terminated || term != nil)
            switch verdict {
            case .wait:
                return nil
            case .silent:
                continue
            case .fire(let repl):
                let tok = tokens[i]
                let span = (tok.fold == "por" && i + 1 < tokens.count
                            && tokens[i + 1].fold == "que") ? 2 : 1
                let surface = patternCapitalise(repl, like: tok.surf)
                let chars = Array(ctx)
                let suffix = String(chars[tokens[i + span - 1].end...])
                for _ in 0..<(chars.count - tok.start) {
                    textDocumentProxy.deleteBackward()
                }
                textDocumentProxy.insertText(surface + suffix)
                localWord = w
                let typedSpan = span == 2
                    ? tok.surf + " " + tokens[i + 1].surf : tok.surf
                let nclass = p8Class1(i + span < tokens.count ? tokens[i + span].fold : nil)
                return (original: typedSpan + suffix,
                        corrected: surface + suffix,
                        frameKey: p9FrameKey(fw: tok.fold,
                                             prev1: i > 0 ? tokens[i - 1].fold : nil,
                                             nclass: nclass),
                        diaryTyped: typedSpan, diaryFinal: surface,
                        prevIsCandidate: i + span - 1 == tokens.count - 2,
                        joined: span == 2)
            }
        }
        return nil
    }

    /// v0.77i (LABLOG entry #53): pattern 10,
    /// the sé frame — se+que+clauseish fires
    /// sé (experiments53b_light's clauseish
    /// scan over the shipped p8 classer).
    /// Returns fire/silent/wait for the se at
    /// idx (que at idx+1).
    private func seDecide(_ idx: Int, tokens: [P8Token], terminated: Bool) -> P9Verdict {
        let tok = tokens[idx]
        guard tok.fold == "se", idx + 1 < tokens.count,
              tokens[idx + 1].fold == "que" else { return .silent }
        let low = tok.surf.lowercased()
        guard low == "se" else { return .silent }
        if tok.surf != low {
            let cap = low.prefix(1).uppercased() + low.dropFirst()
            guard tok.surf == cap && idx == 0 else { return .silent }
        }
        if personal.contains(where: { fold($0) == "se" }) { return .silent }
        if foldedSeeds.contains("se") { return .silent }
        let prev1 = idx > 0 ? tokens[idx - 1].fold : nil
        if patternBlacklist.contains((prev1 ?? "") + "\u{1}se")
            || patternBlacklist.contains("se\u{1}que\u{1}" + (prev1 ?? "")) {
            return .silent
        }
        let folds = tokens.map { $0.fold }
        let n = folds.count
        if idx + 2 >= n { return terminated ? .fire("sé") : .wait }
        let n1 = folds[idx + 2]
        if n1 == "si" || n1 == "no" { return .fire("sé") }
        if (p8Class1(n1) == "NOUN" || p8Class1(n1) == "PART") && !seVerbish2(n1) {
            return .fire("sé")
        }
        var seen = 0
        var j = idx + 2
        while j < min(n, idx + 9) {
            let f = folds[j]
            if seVerbish2(f) { return .fire("sé") }
            if BigramData.seSkip.contains(f) || p8Class1(f) == "DET" || p8Class1(f) == "PRON" {
                seen += 1
                if seen > 4 { return .silent }
                j += 1
                continue
            }
            let cl = p8Class1(f)
            return (cl == "NOUN" || cl == "PART" || cl == "CONTENT") ? .fire("sé") : .silent
        }
        if seen > 0 {
            return (terminated || n >= idx + 9) ? .fire("sé") : .wait
        }
        return terminated ? .silent : .wait
    }

    private func seVerbish2(_ f: String) -> Bool {
        if BigramData.seIrregFinite.contains(f) || BigramData.seIrregSubj.contains(f) {
            return true
        }
        if p8Class1(f) == "VERB" { return true }
        return p8Verbish(f)
    }

    /// The sé retro: se+que candidates re-judged
    /// as the clause grows; a fire rewrites se
    /// in place, and pattern 8's A2 then reads
    /// the accented prev1Surf (the co-fire).
    private func seRetro(typed w: String, punct: Character?, terminated: Bool = false)
        -> (original: String, corrected: String, frameKey: String,
            diaryTyped: String, diaryFinal: String, prevIsCandidate: Bool,
            start: Int)? {
        guard let ctx = textDocumentProxy.documentContextBeforeInput,
              ctx.hasSuffix(w) else { return nil }
        let (tokens, _, _) = p8Sentence(ctx)
        guard tokens.count >= 2, tokens.last?.surf == w else { return nil }
        let term = terminated || punct != nil
        for i in 0..<(tokens.count - 1) {
            switch seDecide(i, tokens: tokens, terminated: term) {
            case .wait:
                return nil
            case .silent:
                continue
            case .fire(let acc):
                let tok = tokens[i]
                let surface = patternCapitalise(acc, like: tok.surf)
                let chars = Array(ctx)
                let suffix = String(chars[tok.end...])
                for _ in 0..<(chars.count - tok.start) {
                    textDocumentProxy.deleteBackward()
                }
                textDocumentProxy.insertText(surface + suffix)
                localWord = w
                return (original: tok.surf + suffix, corrected: surface + suffix,
                        frameKey: "se\u{1}que\u{1}" + (i > 0 ? tokens[i - 1].fold : ""),
                        diaryTyped: tok.surf, diaryFinal: surface,
                        prevIsCandidate: i == tokens.count - 2, start: tok.start)
            }
        }
        return nil
    }

    // MARK: - v0.78i: pattern 11 (ES-03 diacritics)

    /// v0.78i (LABLOG entry #54): pattern 11, the
    /// ES-03 diacritic monosyllables — tu/el/mi/si/
    /// te/de/mas/aun judged by experiments54b11's
    /// fire functions ported road for road over
    /// the pattern-8 sentence tokens, plus the two
    /// diary guards priced in #54 (G-el, G-de).
    /// The bench judges read a whole sentence; on
    /// device the verdict settles only when every
    /// lookahead the judge actually read is real
    /// (the ctx records missing reads) or the
    /// sentence stands terminated — until then the
    /// retro re-judges at each completion.
    private final class P11Ctx {
        var tokens: [P8Token]
        var idx: Int
        var clauseStart: Int
        var term: String
        var prevTerm: String
        var terminated: Bool
        var commaAfterSet: Set<Int>
        var commaBeforeSet: Set<Int>
        var commaAt: [Int]
        var punctComma: Bool
        var readMissing = false
        var readProvisional = false

        init(tokens: [P8Token], idx: Int, clauseStart: Int,
             term: String, prevTerm: String, terminated: Bool,
             commaAfterSet: Set<Int>, commaBeforeSet: Set<Int>,
             commaAt: [Int], punctComma: Bool) {
            self.tokens = tokens
            self.idx = idx
            self.clauseStart = clauseStart
            self.term = term
            self.prevTerm = prevTerm
            self.terminated = terminated
            self.commaAfterSet = commaAfterSet
            self.commaBeforeSet = commaBeforeSet
            self.commaAt = commaAt
            self.punctComma = punctComma
        }

        var fw: String { tokens[idx].fold }
        var clauseIdx: Int { idx - clauseStart }
        var nWords: Int { tokens.count }
        var p1: String? { idx > 0 ? tokens[idx - 1].fold : nil }
        var p1Surf: String? { idx > 0 ? tokens[idx - 1].surf.lowercased() : nil }
        var p2: String? { idx > 1 ? tokens[idx - 2].fold : nil }
        var p3: String? { idx > 2 ? tokens[idx - 3].fold : nil }
        var prevs6: [String] { tokens[max(0, idx - 10)..<idx].map { $0.fold } }

        func next(_ k: Int) -> String? {
            if idx + k >= tokens.count {
                readMissing = true
                return nil
            }
            return tokens[idx + k].fold
        }
        var n1: String? { next(1) }
        var n2: String? { next(2) }
        var n3: String? { next(3) }
        var n4: String? { next(4) }
        var n1Surf: String? {
            if idx + 1 >= tokens.count {
                readMissing = true
                return nil
            }
            return tokens[idx + 1].surf.lowercased()
        }
        var commaAfter: Bool { commaAfterSet.contains(idx) || punctComma }
        var commaBefore: Bool { commaBeforeSet.contains(idx) }
        var laterComma: Bool {
            let v = commaAt.contains(where: { $0 > idx })
            if !v && !terminated { readProvisional = true }
            return v
        }
        var termStr: String {
            if term == "none" && !terminated { readProvisional = true }
            return term
        }
        var settled: Bool { terminated || (!readMissing && !readProvisional) }
    }

    /// The pattern-11 sentence view: pattern 8's
    /// tokens and clause starts, plus the bench's
    /// comma evidence and previous terminator read
    /// off the gaps between tokens.
    private func p11Info(_ ctx: String)
        -> (tokens: [P8Token], clauseStarts: [Int],
            commaAfter: Set<Int>, commaBefore: Set<Int>,
            commaAt: [Int], prevTerm: String) {
        let (tokens, clauseStarts, _) = p8Sentence(ctx)
        let chars = Array(ctx)
        var commaAfter: Set<Int> = []
        var commaBefore: Set<Int> = []
        var commaAt: [Int] = []
        for i in tokens.indices {
            let gapStart = tokens[i].end
            let gapEnd = i + 1 < tokens.count ? tokens[i + 1].start : chars.count
            if gapStart < gapEnd && chars[gapStart..<gapEnd].contains(",") {
                commaAfter.insert(i)
                commaAt.append(i)
            }
            let beforeStart = i > 0 ? tokens[i - 1].end : 0
            if beforeStart < tokens[i].start {
                let gap = chars[beforeStart..<tokens[i].start]
                if let lastNonSpace = gap.last(where: { $0 != " " }),
                   lastNonSpace == "," {
                    commaBefore.insert(i)
                }
            }
        }
        var prevTerm = "none"
        if let first = tokens.first {
            var j = first.start - 1
            while j >= 0 && (chars[j] == " " || chars[j] == "¿" || chars[j] == "¡") {
                j -= 1
            }
            if j >= 0 && ".?!…".contains(chars[j]) {
                prevTerm = String(chars[j])
            }
        }
        return (tokens, clauseStarts, commaAfter, commaBefore, commaAt, prevTerm)
    }

    private func p11FrameKey(fw: String, prev1: String?, nclass: String) -> String {
        "p11\u{1}" + fw + "\u{1}" + (prev1 ?? "") + "\u{1}" + nclass
    }

    private func p11Blocked(fw: String, prev1: String?, nextClass: String?) -> Bool {
        if patternBlacklist.contains((prev1 ?? "") + "\u{1}" + fw) { return true }
        let prefix = "p11\u{1}" + fw + "\u{1}" + (prev1 ?? "") + "\u{1}"
        if let nc = nextClass {
            return patternBlacklist.contains(prefix + nc)
                || patternBlacklist.contains(prefix + "NEXT")
        }
        return patternBlacklist.contains(where: { $0.hasPrefix(prefix) })
    }

    private func p11Nounlike(_ f: String?) -> Bool {
        guard let f else { return false }
        return BigramData.p8NounStrong.contains(f)
            || BigramData.p8Nounlike.contains(f)
    }

    private func p11Nounish(_ f: String?) -> Bool {
        guard let f else { return false }
        return BigramData.p11Nounish.contains(f)
    }

    private func p11NounishS(_ f: String?) -> Bool {
        guard let f else { return false }
        return BigramData.p11NounishStrict.contains(f)
    }

    private func p11FiniteClean(_ f: String) -> Bool {
        BigramData.p8Finite.contains(f) && foldedESSet.contains(f)
            && f.count >= 4
    }

    private func p11PartEnd(_ f: String) -> Bool {
        ["ado", "ada", "ados", "adas", "ido", "ida",
         "idos", "idas", "cho", "cha", "chos", "chas"]
            .contains(where: { f.hasSuffix($0) })
    }

    private func p11StemVariants(_ stem: String) -> [String] {
        var out: [String] = []
        if let r = stem.range(of: "ue", options: .backwards) {
            out.append(String(stem[..<r.lowerBound]) + "o" + String(stem[r.upperBound...]))
        }
        if let r = stem.range(of: "ie", options: .backwards) {
            out.append(String(stem[..<r.lowerBound]) + "e" + String(stem[r.upperBound...]))
        }
        if let r = stem.range(of: "i", options: .backwards) {
            out.append(String(stem[..<r.lowerBound]) + "e" + String(stem[r.upperBound...]))
        }
        return out
    }

    private func p11Verbish(_ f: String?, allowInf: Bool = true) -> Bool {
        guard let f else { return false }
        if BigramData.p11EstarFolds.contains(f)
            || BigramData.p8Copula.contains(f) {
            return true
        }
        if BigramData.p11Func.contains(f) { return false }
        if p11NounishS(f) { return false }
        if BigramData.p11Irreg.contains(f) { return true }
        if p11FiniteClean(f) || BigramData.p8Subj2.contains(f)
            || p8IsGer(f) {
            return true
        }
        if allowInf && BigramData.p8Inf.contains(f) { return true }
        if BigramData.p11ParaForms.contains(f) && !p11PartEnd(f) {
            return true
        }
        for c in ["me", "te", "se", "le", "les", "lo", "la",
                  "los", "las", "nos", "os"] {
            if f.hasSuffix(c) && f.count > c.count + 2 {
                let stem = String(f.dropLast(c.count))
                if p11FiniteClean(stem)
                    || BigramData.p8Subj2.contains(stem)
                    || BigramData.p11Irreg.contains(stem)
                    || BigramData.p8Inf.contains(stem) {
                    return true
                }
            }
        }
        for end in ["as", "es", "an", "en", "a", "e", "o"] {
            if f.hasSuffix(end) && f.count > end.count + 2 {
                let stem = String(f.dropLast(end.count))
                if BigramData.p8Inf.contains(stem + "ar")
                    || BigramData.p8Inf.contains(stem + "er")
                    || BigramData.p8Inf.contains(stem + "ir") {
                    return true
                }
                for v in p11StemVariants(stem) {
                    if BigramData.p8Inf.contains(v + "ar")
                        || BigramData.p8Inf.contains(v + "er")
                        || BigramData.p8Inf.contains(v + "ir") {
                        return true
                    }
                }
            }
        }
        return false
    }

    private func p11Imp2Evidence(_ f: String?, _ n2: String?) -> Bool {
        guard let f else { return false }
        if ["haz", "habla", "bebe", "baja"].contains(f) {
            return n2 != "de" && !p11Nounish(n2)
        }
        if f == "espera" {
            return n2 == nil || p11Verbish(n2)
                || ["que", "un", "una", "a", "por", "aqui",
                    "ahi", "alla", "aca"].contains(n2 ?? "")
                || (n2?.hasSuffix("mente") ?? false)
        }
        if BigramData.p11Imp2.contains(f) && !p11NounishS(f) {
            return true
        }
        if f.hasSuffix("te") && f.count > 4 {
            let stem = String(f.dropLast(2))
            if BigramData.p8Inf.contains(stem + "r")
                || BigramData.p11Imp2.contains(stem) {
                return true
            }
        }
        if (f.hasSuffix("le") || f.hasSuffix("me")) && f.count > 4 {
            let stem = String(f.dropLast(2))
            if BigramData.p11Imp2.contains(stem)
                || BigramData.p8Inf.contains(stem + "r") {
                return true
            }
        }
        return false
    }

    private func p11VerbShape(_ f: String?) -> Bool {
        guard let f, !BigramData.p11Func.contains(f) else { return false }
        if BigramData.p11Irreg.contains(f) || p11FiniteClean(f)
            || BigramData.p8Subj2.contains(f) {
            return true
        }
        if BigramData.p11ParaForms.contains(f) && !p11PartEnd(f) {
            return true
        }
        for c in ["me", "te", "se", "le", "les", "lo", "la",
                  "los", "las", "nos", "os"] {
            if f.hasSuffix(c) && f.count > c.count + 2 {
                let stem = String(f.dropLast(c.count))
                if p11FiniteClean(stem)
                    || BigramData.p11Irreg.contains(stem)
                    || BigramData.p8Inf.contains(stem) {
                    return true
                }
            }
        }
        for end in ["iamos", "iais", "ian", "ias", "ia",
                    "emos", "eis", "an", "as", "a", "e"] {
            if f.hasSuffix(end)
                && BigramData.p8Inf.contains(String(f.dropLast(end.count))) {
                return true
            }
        }
        for end in ["aste", "iste"] {
            if f.hasSuffix(end) {
                let stem = String(f.dropLast(4))
                if BigramData.p8Inf.contains(stem + "ar")
                    || BigramData.p8Inf.contains(stem + "er")
                    || BigramData.p8Inf.contains(stem + "ir") {
                    return true
                }
            }
        }
        if f.hasSuffix("aron") {
            let stem = String(f.dropLast(4))
            if BigramData.p8Inf.contains(stem + "ar")
                || BigramData.p8Inf.contains(stem + "er")
                || BigramData.p8Inf.contains(stem + "ir") {
                return true
            }
        }
        if f.hasSuffix("ieron") {
            let stem = String(f.dropLast(5))
            if BigramData.p8Inf.contains(stem + "ar")
                || BigramData.p8Inf.contains(stem + "er")
                || BigramData.p8Inf.contains(stem + "ir") {
                return true
            }
        }
        for end in ["as", "es", "an", "en", "a", "e", "o"] {
            if f.hasSuffix(end) && f.count > end.count + 2 {
                let stem = String(f.dropLast(end.count))
                if BigramData.p8Inf.contains(stem + "ar")
                    || BigramData.p8Inf.contains(stem + "er")
                    || BigramData.p8Inf.contains(stem + "ir") {
                    return true
                }
                for v in p11StemVariants(stem) {
                    if BigramData.p8Inf.contains(v + "ar")
                        || BigramData.p8Inf.contains(v + "er")
                        || BigramData.p8Inf.contains(v + "ir") {
                        return true
                    }
                }
            }
        }
        return false
    }

    private func p11SubjShape(_ f: String?) -> Bool {
        guard let f, !BigramData.p11Func.contains(f) else { return false }
        if BigramData.p8Subj2.contains(f)
            || BigramData.p11SubjHand.contains(f) {
            return true
        }
        if ["este", "estes", "esten", "estemos"].contains(f) {
            return true
        }
        if BigramData.p11IndHand.contains(f) { return false }
        if ["ia", "ias", "ian", "iamos", "aba", "abas",
            "aban", "abamos"].contains(where: { f.hasSuffix($0) }) {
            return false
        }
        let hasAr = BigramData.p11LemmaAr.contains(f)
        let hasErIr = BigramData.p11LemmaErIr.contains(f)
        if hasAr || hasErIr {
            if f.hasSuffix("a") || f.hasSuffix("as") || f.hasSuffix("an") {
                return hasErIr && !hasAr
            }
            if f.hasSuffix("e") || f.hasSuffix("es") || f.hasSuffix("en") {
                return hasAr && !hasErIr
            }
            return false
        }
        if f.hasSuffix("a") || f.hasSuffix("as") || f.hasSuffix("an") {
            let stem = f.hasSuffix("a")
                ? String(f.dropLast(1)) : String(f.dropLast(2))
            if BigramData.p8Inf.contains(stem + "er")
                || BigramData.p8Inf.contains(stem + "ir") {
                return true
            }
            let o1 = String(f.dropLast(1)) + "o"
            return BigramData.p11LemmaErIr.contains(o1)
        }
        if f.hasSuffix("e") || f.hasSuffix("es") || f.hasSuffix("en") {
            let stem = f.hasSuffix("e")
                ? String(f.dropLast(1)) : String(f.dropLast(2))
            return BigramData.p8Inf.contains(stem + "ar")
        }
        return false
    }

    private func p11PluralV2(_ f: String?) -> Bool {
        guard let f, f.hasSuffix("s"), f.count > 3 else { return false }
        var stems = [String(f.dropLast(1))]
        if f.hasSuffix("es") { stems.append(String(f.dropLast(2))) }
        return stems.contains(where: { p11Nounish($0) || p11Nounlike($0) })
    }

    private func p11Verbish2sg(_ f: String?) -> Bool {
        guard let f, !BigramData.p11Func.contains(f) else { return false }
        if ["es", "mas", "pues", "despues", "antes",
            "entonces", "gracias"].contains(f) {
            return false
        }
        if !((f.hasSuffix("s") && !f.hasSuffix("mos"))
             || f.hasSuffix("ste")) {
            return false
        }
        if !p11VerbShape(f) { return false }
        if f.hasSuffix("ste") { return true }
        if p11NounishS(f) && !p11PluralV2(f) { return false }
        return true
    }

    private func p11Verbish3sg(_ f: String?) -> Bool {
        guard let f, !BigramData.p11Func.contains(f) else { return false }
        if BigramData.p11EstarFolds.contains(f)
            || BigramData.p8Copula.contains(f) {
            return true
        }
        if p11SubjShape(f) { return false }
        if !p11VerbShape(f) { return false }
        if f.hasSuffix("o") {
            return !p11NounishS(f) || f == "dio" || f == "vio"
        }
        if p11NounishS(f) {
            return BigramData.p11FShareHigh.contains(f)
                && !f.hasPrefix("a") && !f.hasPrefix("ha")
        }
        return true
    }

    private func p11Finite2sg(_ f: String?) -> Bool {
        guard let f else { return false }
        return p11Verbish(f) && f.hasSuffix("s")
            && !f.hasSuffix("mos")
            && !["es", "mas", "pues", "despues", "antes",
                 "entonces", "gracias"].contains(f)
    }

    private func p11FireTu(_ c: P11Ctx) -> Bool {
        let n1 = c.n1
        let n1c = p8Class1(n1)
        if p11Verbish2sg(n1) || p11Imp2Evidence(n1, c.n2) {
            return true
        }
        if p8IsGer(n1) { return true }
        if n1c == "PART" && !p11Nounish(c.n2)
            && !["NOUN", "CONTENT"].contains(p8Class1(c.n2)) {
            return true
        }
        if let n1, BigramData.p8Clitics.contains(n1) { return true }
        if let n1, ["no", "tambien", "tampoco", "ya", "si",
                    "y", "o", "quien", "quienes", "nunca",
                    "jamas", "siempre", "que", "como",
                    "donde", "cuando", "cual", "cuanto",
                    "ni", "pero", "por", "yo", "conmigo",
                    "contigo", "consigo", "deprisa",
                    "aprisa", "porque"].contains(n1) {
            return true
        }
        if n1 == "verdad" && p11Finite2sg(c.p1) { return true }
        if ["ADV", "DET", "PREP"].contains(n1c) { return true }
        if n1 == "mismo" || n1 == "misma" {
            return !p11Nounlike(c.n2)
        }
        if n1 == "primero" {
            if ["es", "era", "fue"].contains(c.p1 ?? "") {
                return false
            }
            return c.idx == 0 || p11Verbish(c.n2)
                || p11Finite2sg(c.p1)
                || (c.p1.map { BigramData.p8Inf.contains($0) } ?? false)
                || ["que", "en", "de", "a"].contains(c.n2 ?? "")
        }
        if n1 == "a" && p11Verbish(c.n2) { return true }
        if let n1, BigramData.p11PersonNouns.contains(n1) {
            if p11Finite2sg(c.p1) { return true }
            if c.clauseIdx == 0 {
                return !p11Nounish(c.n2)
                    && !["NOUN", "CONTENT"].contains(p8Class1(c.n2))
            }
            if ["es", "era", "fue"].contains(c.p1 ?? "") {
                return c.commaAfter || c.n2 == nil
            }
        }
        if p11Finite2sg(c.p1) {
            if n1c == "UNKNOWN"
                && (c.n2 == nil || p11Verbish(c.n2)
                    || ["que", "y"].contains(c.n2 ?? "")) {
                return true
            }
        }
        if n1 == nil { return true }
        return false
    }

    private func p11FireEl(_ c: P11Ctx) -> Bool {
        let n1 = c.n1
        let n1c = p8Class1(n1)
        let p1 = c.p1
        if let s = c.n1Surf, s.first?.isUppercase == true, c.idx > 0 {
            return false
        }
        if n1 == "te" {
            return (c.n2.map { BigramData.p8Clitics.contains($0) } ?? false)
                || p11Verbish(c.n2)
        }
        if n1 == "habla" && c.n2 == "de" { return false }
        if p11Verbish3sg(n1) { return true }
        if n1 == "quien" { return true }
        if p1 == "que" && p11SubjShape(n1) && p11VerbShape(n1) {
            return true
        }
        if ["la", "lo", "las", "los"].contains(n1 ?? "") {
            return p11Verbish(c.n2)
                || (c.n2.map { BigramData.p8Clitics.contains($0) } ?? false)
                || c.n2 == nil
        }
        if let n1, BigramData.p8Clitics.contains(n1) { return true }
        if ["no", "tambien", "tampoco", "ya", "si",
            "o", "y", "ni"].contains(n1 ?? "") {
            return true
        }
        if ["solo", "sola", "seguro"].contains(n1 ?? "") {
            return p11Verbish3sg(c.n2) || c.n2 == nil
        }
        if ["bien", "mal"].contains(n1 ?? "") {
            return p11Verbish3sg(c.n2)
        }
        if ["mas", "menos", "muy", "tan", "poco",
            "mucho"].contains(n1 ?? "") {
            let n2 = c.n2
            return (p11Verbish3sg(n2)
                    && !(n2.map { BigramData.p8AdjWords.contains($0) } ?? false)
                    && !["ante", "ente", "iente"].contains(where: { (n2 ?? "").hasSuffix($0) }))
                || n2 == "a" || n2 == "mismo" || n2 == "misma"
                || n2 == nil
        }
        if n1c == "ADV" || (n1?.hasSuffix("mente") ?? false) {
            let n2 = c.n2
            if p11Verbish3sg(n2)
                && !(n2.map { BigramData.p8AdjWords.contains($0) } ?? false)
                && !["ante", "ente", "iente", "ado", "ada",
                     "ido", "ida", "ble"].contains(where: { (n2 ?? "").hasSuffix($0) }) {
                return true
            }
            if (n2.map { BigramData.p8Clitics.contains($0) } ?? false)
                || n2 == "mismo" || n2 == "misma" || n2 == nil {
                return true
            }
            if ["siempre", "nunca", "jamas", "tambien",
                "tampoco", "ya", "aun", "todavia", "apenas",
                "casi", "incluso"].contains(n1 ?? "") {
                return ["a", "que", "y", "o", "ni"].contains(n2 ?? "")
            }
            return false
        }
        if n1 == "mismo" || n1 == "misma" {
            let leftOK = ["es", "era", "fue", "son", "que", "y"].contains(p1 ?? "")
                || (p1.map { BigramData.p11PrepsEl.contains($0) } ?? false)
            if c.n2 == nil { return leftOK }
            if ["que", "y", "o"].contains(c.n2 ?? "") { return leftOK }
            return p11Verbish3sg(c.n2)
                || ["aunque", "pero"].contains(c.n2 ?? "")
                || ["ADV", "PREP", "DET"].contains(p8Class1(c.n2))
        }
        if let p1, BigramData.p11PrepsEl.contains(p1) {
            if ["pero", "y", "o", "si", "no", "ni", "eh",
                "donde", "como", "quien"].contains(n1 ?? "") {
                return true
            }
            if n1 == "cuando" {
                return p11Verbish3sg(c.n2) || c.n2 == nil
            }
            if n1 == "por" || n1 == "a" {
                return p11Verbish(c.n2)
                    || (c.n2.map { BigramData.p8Inf.contains($0) } ?? false)
                    || p8Class1(c.n2) == "DET" || c.n2 == nil
            }
            if n1 == "excepto" {
                return p11Verbish3sg(c.n2)
                    || p8Class1(c.n2) == "DET" || c.n2 == nil
            }
            if n1 == "claro" { return c.n2 == "que" }
            if n1 == "que" && (p1 == "a" || p1 == "de") {
                return true
            }
            if n1 == "que"
                && ["sabe", "sabes", "dice", "dicen", "dijo",
                    "pregunta", "preguntan"].contains(p1) {
                return p11Verbish(c.n2)
            }
            if !["NOUN", "CONTENT", "UNKNOWN", "DET",
                 "PART"].contains(n1c)
                && !p11Nounish(n1)
                && !["bien", "mal", "mas", "menos", "de",
                     "que", "cual"].contains(n1 ?? "") {
                return true
            }
        }
        if n1 == nil {
            if c.idx == 0
                || (p1.map { BigramData.p11PrepsEl.contains($0) } ?? false)
                || ["que", "y", "o", "ni", "es", "era", "fue",
                    "son", "esta", "estaba", "estan", "no",
                    "fuera", "fuese", "sea", "sean"].contains(p1 ?? "") {
                return true
            }
            return (p11Verbish(p1) || p8Class1(p1) == "PART")
                && [".", "!", "?"].contains(c.termStr)
        }
        return false
    }

    private func p11FireMi(_ c: P11Ctx) -> Bool {
        let p1 = c.p1
        let n1 = c.n1
        let n1c = p8Class1(n1)
        guard let p1, BigramData.p11PrepsMi.contains(p1) else {
            return false
        }
        if ["me", "y", "o", "pero", "sino", "ni", "cuando",
            "porque", "al", "mientras"].contains(n1 ?? "") {
            return true
        }
        if n1 == "entonces" {
            return p11Verbish(c.n2) || c.n2 == nil
                || ["que", "y"].contains(c.n2 ?? "")
        }
        if n1 == "solo" || n1 == "sola" {
            return c.n2 == nil || p11Verbish(c.n2)
        }
        if (n1 == "tal" || n1 == "otra") && c.n2 == "vez" {
            return true
        }
        if let n1, BigramData.p11PersonNouns.contains(n1) {
            if p11Verbish(c.n2)
                || ["que", "y", "e"].contains(c.n2 ?? "") {
                return true
            }
            return c.n2 == nil && p1 == "a" && p11Verbish(c.p2)
        }
        if n1 == "primero" {
            return c.n2 == nil || p11Verbish(c.n2)
                || ["que", "en", "de", "a"].contains(c.n2 ?? "")
        }
        if ["mismo", "misma", "otro", "otra", "otros",
            "otras", "mal", "bien"].contains(n1 ?? "") {
            return !p11Nounish(c.n2) && !p11Nounlike(c.n2)
        }
        if p11Verbish(n1) { return true }
        if n1c == "ADV" || (n1?.hasSuffix("mente") ?? false) {
            return true
        }
        if n1c == "PART"
            && ["NOUN", "CONTENT"].contains(p8Class1(c.n2)) {
            return false
        }
        if c.n2 == "mio" || c.n2 == "mia" { return true }
        if p11Nounish(n1) && p11PluralV2(n1) { return true }
        if ["NOUN", "CONTENT", "UNKNOWN"].contains(n1c)
            || p11Nounish(n1) {
            return false
        }
        return true
    }
    private func p11FireSi(_ c: P11Ctx) -> Bool {
        let p1 = c.p1
        let n1 = c.n1
        if c.p1Surf == "sí"
            && (p11Verbish(n1)
                || (n1.map { BigramData.p11SubjProns.contains($0) } ?? false)
                || (n1.map { BigramData.p8Clitics.contains($0) } ?? false)) {
            return false
        }
        if ["mismo", "misma", "mismos", "mismas"].contains(n1 ?? "") {
            return true
        }
        if n1 == "o"
            && (p1 == "que"
                || (c.clauseIdx == 0 && c.prevTerm == "?")) {
            return true
        }
        if n1 == "que" { return true }
        if n1 == nil {
            if p1 == "o" {
                return c.prevTerm == "?" || c.termStr == "?"
                    || ["que", "eso", "o"].contains(c.p2 ?? "")
            }
            return ["que", "eso", "ah", "oh", "bueno", "pues",
                    "claro", "eh", "yo", "ya"].contains(p1 ?? "")
                || c.p1Surf == "sí"
                || c.prevTerm == "?"
                || (p11Nounish(p1) && [".", "!"].contains(c.termStr))
                || (c.idx == 0 && c.nWords == 1)
        }
        if let n1, BigramData.p11SiVoc.contains(n1) { return true }
        if p1 == "eso" { return true }
        if let p1, BigramData.p8Copula.contains(p1),
           n1 == nil || n1 == "que" || n1 == "o" {
            return true
        }
        if n1 == "si" {
            return c.commaAfter
                && !p11Verbish2sg(c.n2) && !p11Verbish3sg(c.n2)
                && (c.prevTerm == "?" || c.prevTerm == "."
                    || c.p1Surf == "sí"
                    || c.n2 == "que" || c.n2 == "o" || c.n2 == nil)
        }
        if n1 == "asi" {
            return ((c.n2.map { BigramData.p11EstarFolds.contains($0) } ?? false)
                    || (c.n2.map { BigramData.p8Copula.contains($0) } ?? false))
                && c.n3 != "como" && c.n3 != "que"
                && c.prevTerm == "?"
        }
        if n1 == "pero" {
            if p1 == "eso" { return true }
            if p1 == "que" && c.commaAfter
                && (c.p2.map { BigramData.p11SayPrev2.contains($0) } ?? false) {
                return true
            }
            if c.clauseIdx == 0 {
                if !c.laterComma || c.prevTerm == "?" {
                    return true
                }
                let n2 = c.n2
                return ["no", "me", "te", "se", "lo", "la"].contains(n2 ?? "")
                    && c.n3 != nil
                    && (c.n3?.hasSuffix("o") ?? false)
                    && p11VerbShape(c.n3)
            }
            return false
        }
        if n1 == "por" && c.clauseIdx == 0 && !c.laterComma
            && (["supuesto", "cierto", "eso", "que",
                 "favor"].contains(c.n2 ?? "")
                || (c.n2.map { BigramData.p8Clitics.contains($0) } ?? false)
                || c.prevTerm == "?") {
            return true
        }
        if c.commaAfter && c.clauseIdx == 0 {
            if n1 == "por"
                && ["supuesto", "cierto"].contains(c.n2 ?? "") {
                return true
            }
            if ["por", "tambien", "tampoco", "seguro",
                "verdad"].contains(n1 ?? "")
                && c.prevTerm == "?" {
                return true
            }
        }
        if p1 == "que" {
            if c.commaAfter {
                if ["es", "esta", "estoy", "soy",
                    "porque"].contains(n1 ?? "") {
                    return c.p2.map { BigramData.p11SayPrev2.contains($0) } ?? false
                }
                if ["NOUN", "CONTENT", "UNKNOWN"].contains(p8Class1(n1))
                    || (n1.map { BigramData.p8Clitics.contains($0) } ?? false) {
                    return c.p2.map { BigramData.p11SayPrev2.contains($0) } ?? false
                }
                return true
            }
            if p11Verbish(n1)
                && (c.p2.map { BigramData.p11SayPrev2.contains($0) } ?? false) {
                return true
            }
            return false
        }
        if c.clauseIdx == 0 && !c.laterComma {
            if c.prevTerm == "?"
                && ((n1.map { BigramData.p8Clitics.contains($0) } ?? false)
                    || (n1.map { BigramData.p11SubjProns.contains($0) } ?? false)
                    || n1 == "no"
                    || (n1.map { BigramData.p11EstarFolds.contains($0) } ?? false)
                    || (n1.map { BigramData.p8Copula.contains($0) } ?? false)
                    || p11Verbish2sg(n1)
                    || ((n1?.hasSuffix("o") ?? false)
                        || (n1?.hasSuffix("mos") ?? false))
                        && p11VerbShape(n1)) {
                return true
            }
            if ["es", "esta", "estoy", "soy"].contains(n1 ?? "") {
                return true
            }
            if let n1, BigramData.p8Clitics.contains(n1), c.n2 != "hay",
               p11Verbish(c.n2)
                || ["del", "de", "que", "mas"].contains(c.n2 ?? "")
                || p8Class1(c.n2) == "DET" {
                return true
            }
            if n1 == "y" { return true }
            if n1 == "eso" {
                if !p11Verbish(c.n2) { return true }
                if let n2 = c.n2, BigramData.p8Copula.contains(n2) {
                    return ["verdad", "asi", "cierto", "todo",
                            "lo"].contains(c.n3 ?? "") || c.n3 == nil
                }
                return (c.n2?.hasSuffix("o") ?? false)
                    && p11VerbShape(c.n2)
                    && (c.prevTerm == "?" || c.commaAfter)
            }
            if n1 == "ya" {
                if p11Verbish(c.n2) { return true }
                if let n2 = c.n2, BigramData.p8Clitics.contains(n2) {
                    if p11Verbish(c.n3) { return true }
                    return (c.n3.map { BigramData.p8Clitics.contains($0) } ?? false)
                        && p11Verbish(c.n4)
                }
                return false
            }
            if n1 == "yo" && !p11SubjShape(c.n2) { return true }
            if n1 == "no" {
                if let n2 = c.n2, BigramData.p8Clitics.contains(n2) {
                    return true
                }
                let n2 = c.n2
                return ["se", "soy", "estoy", "voy", "es",
                        "esta", "estan", "son", "era",
                        "fue"].contains(n2 ?? "")
                    || ((n2?.hasSuffix("o") ?? false)
                        && p11VerbShape(n2))
            }
            if ["el", "un", "una", "la"].contains(n1 ?? "") {
                return c.commaAfter || c.prevTerm == "?"
            }
            if n1 == "en" {
                return c.commaAfter || c.prevTerm == "?"
            }
            if n1 == "ya" && c.n2 == nil { return true }
            if n1 == "a" {
                return p8Class1(c.n2) == "DET" || p11Nounish(c.n2)
            }
            if (n1?.hasSuffix("o") ?? false) && p11VerbShape(n1) {
                return true
            }
            if (n1?.hasSuffix("mos") ?? false) && p11VerbShape(n1) {
                return true
            }
        }
        return false
    }

    private func p11FireTe(_ c: P11Ctx) -> Bool {
        let p1 = c.p1
        let n1 = c.n1
        if c.idx == 0 && n1 == nil && c.nWords == 1 {
            return true
        }
        let artPrev = ["el", "un", "del", "al", "ese", "este",
                       "otro", "cada", "esta", "esa", "algun",
                       "alguna", "algunos", "algunas",
                       "cualquier"].contains(p1 ?? "")
            && !["él", "éste", "ése", "ésta", "ésa", "éstos",
                 "ésos", "éstas", "ésas"].contains(c.p1Surf ?? "")
        let quantPrev = ["su", "mi", "tu", "mucho", "poco",
                         "mas", "tanto", "tanta"].contains(p1 ?? "")
            && c.p1Surf != "tú" && c.p1Surf != "mí"
        if let n1, BigramData.p8Clitics.contains(n1) {
            if (artPrev || p1 == "de") && c.commaAfter {
                return true
            }
            return p1 == "de"
                && ["me", "te", "se", "le", "les",
                    "nos"].contains(n1)
                && p11Verbish(c.n2)
        }
        if artPrev || p1 == "de" {
            if let n1, BigramData.p11TeaAdj.contains(n1) {
                return true
            }
            if let n1, BigramData.p11EstarFolds.contains(n1) {
                return !p11Verbish(c.n2)
            }
            if p11VerbShape(n1) && n1 != "es" && n1 != "son" {
                return false
            }
            return true
        }
        if ["buen", "bueno", "mal", "rico", "autentico",
            "verdadero", "gran", "grande"].contains(p1 ?? "")
            && !p11VerbShape(n1) {
            return true
        }
        if quantPrev && !p11VerbShape(n1) { return true }
        if let n1, BigramData.p11EstarFolds.contains(n1) {
            return !p11Verbish(c.n2) && p8Class1(c.n2) != "VERB"
        }
        if p11VerbShape(n1) && n1 != "es" && n1 != "son" {
            return false
        }
        if let n1, BigramData.p11TeaAdj.contains(n1) {
            return true
        }
        if c.clauseIdx == 0
            && ["con", "de", "a", "por", "para",
                "sin"].contains(n1 ?? "")
            && !p11Verbish(c.n2) {
            return true
        }
        if c.clauseIdx == 0 && p11Nounlike(n1)
            && !p11VerbShape(n1) {
            return true
        }
        if let p1, p8Class1(p1) == "PART",
           n1 == "al" || n1 == "a" || n1 == "para" || n1 == nil {
            return true
        }
        if (p1 == "o" || p1 == "y") && n1 == nil
            && (p11VerbShape(c.p2) || p11Nounish(c.p2)) {
            return true
        }
        if p11Nounish(p1)
            && (p11Nounish(n1) || n1 == "o" || n1 == "y") {
            return true
        }
        if let p1, p11VerbShape(p1)
            || BigramData.p8Inf.contains(p1),
           n1 == nil
            || (n1.map { BigramData.p11TeaAdj.contains($0) } ?? false)
            || ["con", "para", "de", "sin", "verdad", "y",
                "sobre", "o", "por"].contains(n1 ?? "")
            || (n1.map { BigramData.p11EstarFolds.contains($0) } ?? false)
            || (n1.map { BigramData.p11PersonNouns.contains($0) } ?? false) {
            return true
        }
        return false
    }

    private func p11DeRoad(_ c: P11Ctx) -> Bool {
        let p1 = c.p1
        let n1 = c.n1
        let n1c = p8Class1(n1)
        if c.p1Surf == "sé" { return false }
        if ["me", "te", "le", "se", "nos", "les"].contains(p1 ?? "") {
            if p1 == "se"
                && ["que", "donde", "cuando", "como", "cual",
                    "quien"].contains(n1 ?? "") {
                return false
            }
            return true
        }
        if p1 == "os" {
            return ["que", "no", "cuando", "para",
                    "yo"].contains(c.p2 ?? "") || c.p3 == "que"
        }
        if let n1, BigramData.p11DePhrase.contains(n1)
            || BigramData.p11TimeNouns.contains(n1) {
            return false
        }
        if ["lo", "la", "los", "las"].contains(p1 ?? "") {
            if n1 == "y"
                || ["yo", "ella", "usted", "nosotros",
                    "nosotras", "vosotros", "vosotras",
                    "ellos", "ellas", "ustedes"].contains(n1 ?? "") {
                return true
            }
            if n1 == "a" && p11Nounlike(c.n2) { return true }
            return false
        }
        if p11SubjShape(p1) && c.p2 == "que" {
            return n1c == "DET"
                && (c.n2.map { BigramData.p11ImpNouns.contains($0) } ?? false)
        }
        if p1 == "que" {
            if !(c.p2.map { BigramData.p11Volition.contains($0) } ?? false)
                && !(c.p3.map { BigramData.p11Volition.contains($0) } ?? false)
                && !p11SubjShape(c.p2) {
                return false
            }
            let strong = ["quiero", "quieres", "quiere",
                          "queremos", "quieren", "espero",
                          "esperas", "espera", "esperan",
                          "pido", "pides", "pide", "piden",
                          "necesito", "necesitas", "necesita",
                          "necesitan", "ojala",
                          "para"].contains(c.p2 ?? "")
            if n1c == "DET" {
                if (c.n2.map { BigramData.p11ImpNouns.contains($0) } ?? false)
                    || strong {
                    return true
                }
                return p11Nounish(c.n2) && p11Verbish(c.n3)
            }
            if let n1, BigramData.p11DeNouns.contains(n1) {
                return true
            }
            if n1c == "CONTENT" && p11Nounish(c.n2) {
                return true
            }
            if n1 == "a" && p11Nounish(c.n2) { return true }
            if (n1.map { BigramData.p11SubjProns.contains($0) } ?? false)
                || n1 == "para" {
                return true
            }
            return false
        }
        if ["no", "nunca", "jamas"].contains(p1 ?? "") {
            if n1 == "mas" || n1 == "nada" { return true }
            if ["parte", "lugar", "paso", "tiempo", "dinero",
                "permiso", "importancia", "cuenta", "credito",
                "cosas"].contains(n1 ?? "") && c.n2 != "de" {
                return true
            }
            return n1c == "DET"
                && (c.n2.map { BigramData.p11ImpNouns.contains($0) } ?? false)
        }
        if p1 == "quizas" || p1 == "quiza" {
            return n1c == "DET"
                && (c.n2.map { BigramData.p11ImpNouns.contains($0) } ?? false)
        }
        if ["cuando", "donde", "mientras",
            "hasta"].contains(p1 ?? "") {
            if p11Verbish(c.p2)
                || ["que", "no", "y"].contains(c.p2 ?? "") {
                if n1c == "DET" {
                    return c.n2.map { BigramData.p11ImpNouns.contains($0) } ?? false
                }
                return ["resultado", "fruto",
                        "frutos"].contains(n1 ?? "")
            }
            return false
        }
        if let p1, BigramData.p11SubjProns.contains(p1),
           p1 != "el" && p1 != "tu", c.p2 == "que" {
            return n1c == "DET"
                && !["mi", "tu", "su", "mis", "tus",
                     "sus"].contains(n1 ?? "")
        }
        if c.p1Surf == "él" || c.p1Surf == "tú" {
            return n1c == "DET"
                && !["mi", "tu", "su", "mis", "tus",
                     "sus"].contains(n1 ?? "")
                && (c.p2 == "que"
                    || (c.p2.map { BigramData.p11Volition.contains($0) } ?? false))
        }
        if n1 == "a" && p11Nounlike(c.n2),
           let p1, !BigramData.p11Func.contains(p1),
           !BigramData.p8Dets.contains(p1) {
            return true
        }
        if let n1, BigramData.p8Preps.contains(n1),
           p11Nounlike(p1),
           ["el", "la", "que"].contains(c.p2 ?? "") {
            return true
        }
        if n1c == "DET"
            && (c.n2.map { BigramData.p11ImpNouns.contains($0) } ?? false)
            && ((p1 == "y"
                 && (p11Verbish(c.p2)
                     || c.p2 == "que" || c.p2 == "no"))
                || (c.p1Surf?.first?.isUppercase ?? false)) {
            return true
        }
        if c.idx == 0 {
            if n1 == "gracias" { return true }
            if n1 == "a"
                && (p11Nounish(c.n2)
                    || ["luz", "conocer", "entender",
                        "saber"].contains(c.n2 ?? "")) {
                return true
            }
            if (n1 == "este" || n1 == "ese")
                && p11Nounish(c.n2)
                && ["al", "a", "para"].contains(c.n3 ?? "") {
                return true
            }
            if ["la", "el", "un", "una", "las",
                "los"].contains(n1 ?? "")
                && (c.n2.map { BigramData.p11ImpNouns.contains($0) } ?? false)
                && (p11Verbish3sg(c.n3)
                    || ["cuando", "que", "al"].contains(c.n3 ?? "")
                    || (c.n3 == "a"
                        && !["otro", "otra", "otros", "otras",
                             "un", "una"].contains(c.n4 ?? ""))
                    || (c.n3 == nil
                        && [".", "!"].contains(c.termStr))) {
                return true
            }
            return false
        }
        return false
    }

    private func p11MasGuardBlock(_ c: P11Ctx) -> Bool {
        let n1 = c.n1
        if n1 == "nada" { return false }
        if let p1 = c.p1, BigramData.p8Inf.contains(p1) {
            return false
        }
        if ["la", "lo", "las", "los", "le", "les", "me",
            "te", "se"].contains(n1 ?? "")
            && p11Verbish(c.n2) && !p11Nounish(c.n2) {
            if n1 == "me" && c.n2 == "vale" { return false }
            return true
        }
        if p11Verbish(n1) && !p11Nounish(n1)
            && !p11SubjShape(n1)
            && !(n1.map { BigramData.p8AdjWords.contains($0) } ?? false)
            && !["ante", "ente", "iente", "ado", "ada",
                 "ido", "ida"].contains(where: { (n1 ?? "").hasSuffix($0) })
            && p8Class1(n1) != "ADV" {
            if n1?.hasSuffix("o") ?? false {
                return c.n2 == "yo"
            }
            return true
        }
        return false
    }

    private func p11FireMas(_ c: P11Ctx) -> Bool {
        let n1 = c.n1
        let prevs = c.prevs6
        if prevs.contains(where: { BigramData.p11Correl.contains($0) }) {
            return true
        }
        if prevs.contains("mas") && !p11Verbish3sg(c.p1) {
            return true
        }
        if c.clauseIdx == 0 && c.commaBefore {
            if n1 == "vale" { return true }
            return !p11MasGuardBlock(c)
        }
        if ["la", "lo", "las", "los"].contains(n1 ?? "")
            && p11Verbish(c.n2) && c.clauseIdx == 0 {
            return false
        }
        if c.idx == 0 && c.commaAfter
            && (p11Verbish(n1)
                || ((n1.map { BigramData.p8Clitics.contains($0) } ?? false)
                    && p11Verbish(c.n2))) {
            return false
        }
        return true
    }

    private func p11FireAun(_ c: P11Ctx) -> Bool {
        let n1 = c.n1
        if c.p1 == "ni" { return false }
        if ["cuando", "si", "asi"].contains(n1 ?? "") {
            return false
        }
        if p8IsGer(n1) {
            if let n1, ["me", "te", "se", "le", "les", "lo",
                        "la", "los", "las", "nos",
                        "os"].contains(where: {
                            n1.hasSuffix($0) && n1.count > $0.count + 3
                        }) {
                return p11Verbish(c.p1) || c.clauseIdx == 0
            }
            return c.clauseIdx == 0
                && !["sabiendo", "siendo", "teniendo",
                     "pudiendo", "queriendo", "haciendo",
                     "diciendo", "viendo", "yendo",
                     "estando", "habiendo"].contains(n1 ?? "")
        }
        if n1 != "no" && p11SubjShape(n1) { return false }
        if n1 == "no" {
            let n2 = c.n2
            if ["ha", "han", "he", "has", "es",
                "se"].contains(n2 ?? "")
                || (n2.map { BigramData.p11EstarFolds.contains($0) } ?? false) {
                return true
            }
            if let n2, BigramData.p8Clitics.contains(n2) {
                if let n3 = c.n3, BigramData.p8Clitics.contains(n3) {
                    return p11Verbish(c.n4)
                        && (!p11SubjShape(c.n4)
                            || (c.n4.map { BigramData.p11P6APlains.contains($0) } ?? false))
                }
                return p11Verbish(c.n3)
                    && (!p11SubjShape(c.n3)
                        || (c.n3.map { BigramData.p11P6APlains.contains($0) } ?? false))
            }
            if p11SubjShape(n2)
                && !(n2.map { BigramData.p11P6APlains.contains($0) } ?? false) {
                return false
            }
            return true
        }
        if n1 == "mas" || n1 == "menos" {
            if (c.p1.map { BigramData.p11EstarFolds.contains($0) } ?? false)
                || (c.p1.map { BigramData.p8Copula.contains($0) } ?? false)
                || (p11Verbish(c.p1)
                    && !(c.p1.map { BigramData.p8Inf.contains($0) } ?? false)) {
                return true
            }
            if c.p1 == "y" { return true }
            return c.p1 == nil && c.clauseIdx == 0
        }
        if n1 == "mejor" || n1 == "peor" {
            return (c.p1.map { BigramData.p8Copula.contains($0) } ?? false)
                || (c.p1.map { BigramData.p11EstarFolds.contains($0) } ?? false)
        }
        if let n1, BigramData.p8Clitics.contains(n1),
           p11Verbish3sg(c.n2) && !p11Nounish(c.n2) {
            return true
        }
        if n1 == "verdad" { return true }
        if n1 == "pero" { return true }
        if n1 == "todos" || n1 == "todas" { return true }
        if ["aqui", "ahi", "alli", "alla",
            "aca"].contains(n1 ?? "") {
            return p11Verbish(c.p1)
                || (c.p1.map { BigramData.p11EstarFolds.contains($0) } ?? false)
                || (c.p1.map { BigramData.p8Copula.contains($0) } ?? false)
                || c.clauseIdx == 0
        }
        if n1 == "que" && p11Verbish(c.n2) { return true }
        if n1 == "en" {
            if p11Verbish(c.p1)
                || (c.p1.map { BigramData.p11EstarFolds.contains($0) } ?? false) {
                return true
            }
            if c.p1 == nil && c.clauseIdx == 0 { return true }
            return c.p1 == "y"
                && (p11Verbish(c.p2)
                    || (c.p2.map { BigramData.p11EstarFolds.contains($0) } ?? false)
                    || p11Nounish(c.p2))
        }
        if (c.p1.map { BigramData.p11EstarFolds.contains($0) } ?? false)
            && ["PART", "ADV", "CONTENT",
                "NOUN"].contains(p8Class1(n1)) {
            return true
        }
        if n1 == "bastante" { return false }
        if p11VerbShape(n1) && !p11SubjShape(n1) {
            return !p11NounishS(n1)
                || (n1.map { BigramData.p11Irreg.contains($0) } ?? false)
                || (n1.map { BigramData.p11ParaForms.contains($0) } ?? false)
        }
        if n1 == nil { return true }
        return false
    }

    private func p11Judge(_ c: P11Ctx) -> Bool {
        switch c.fw {
        case "tu": return p11FireTu(c)
        case "el": return p11FireEl(c)
        case "mi": return p11FireMi(c)
        case "si": return p11FireSi(c)
        case "te": return p11FireTe(c)
        case "de": return p11DeRoad(c)
        case "mas": return p11FireMas(c)
        case "aun": return p11FireAun(c)
        default: return false
        }
    }

    /// G-el (LABLOG #54): él stands down after an
    /// estar/ser form when a nounish word follows
    /// ("ahí está el libro"); the clause-END road
    /// stays open.
    private func p11GuardEl(_ c: P11Ctx) -> Bool {
        guard let p1 = c.p1,
              BigramData.p11EstarSer.contains(p1),
              let n1 = c.n1 else { return false }
        return ["NOUN", "DET"].contains(p8Class1(n1))
            || BigramData.p8AdjWords.contains(n1)
    }

    /// G-de (LABLOG #54): dé stands down before a
    /// nounish next that is not one of the priced
    /// dé-nouns ("haga os de MyKeys" stays plain;
    /// "me dé dinero" still fires).
    private func p11GuardDe(_ c: P11Ctx) -> Bool {
        guard let n1 = c.n1,
              !BigramData.p11DeNouns.contains(n1) else {
            return false
        }
        return ["NOUN", "CONTENT", "UNKNOWN"].contains(p8Class1(n1))
            || p11Nounish(n1)
    }

    private func p11Decide(_ idx: Int, tokens: [P8Token],
                           clauseStarts: [Int],
                           commaAfter: Set<Int>,
                           commaBefore: Set<Int>,
                           commaAt: [Int], prevTerm: String,
                           term: String, terminated: Bool,
                           punctComma: Bool) -> P9Verdict {
        let tok = tokens[idx]
        guard let target = BigramData.p11Targets[tok.fold]
        else { return .silent }
        let low = tok.surf.lowercased()
        guard low == tok.fold else { return .silent }
        if tok.surf != low {
            let cap = low.prefix(1).uppercased() + low.dropFirst()
            guard tok.surf == cap && idx == 0 else { return .silent }
        }
        if personal.contains(where: { fold($0) == tok.fold }) {
            return .silent
        }
        if foldedSeeds.contains(tok.fold) { return .silent }
        let c = P11Ctx(tokens: tokens, idx: idx,
                       clauseStart: clauseStarts[idx],
                       term: term, prevTerm: prevTerm,
                       terminated: terminated,
                       commaAfterSet: commaAfter,
                       commaBeforeSet: commaBefore,
                       commaAt: commaAt, punctComma: punctComma)
        let nclass = p8Class1(c.n1)
        if p11Blocked(fw: tok.fold, prev1: c.p1,
                      nextClass: (idx + 1 < tokens.count || terminated)
                          ? nclass : nil) {
            return .silent
        }
        var fire = p11Judge(c)
        if fire && tok.fold == "el" && p11GuardEl(c) { fire = false }
        if fire && tok.fold == "de" && p11GuardDe(c) { fire = false }
        if !c.settled { return .wait }
        return fire ? .fire(target) : .silent
    }

    private var p11StashedFrameKey: String? = nil

    /// Pattern 11's forward road: a candidate
    /// decidable at its own completion (the
    /// terminator is the lookahead); the rest
    /// defers to the retro.
    private func pattern11Forward(prev: [String], typed w: String,
                                  punct: Character?) -> String? {
        p11StashedFrameKey = nil
        let fw = fold(w)
        guard BigramData.p11Targets[fw] != nil else { return nil }
        guard let ctx = textDocumentProxy.documentContextBeforeInput,
              ctx.hasSuffix(w) else { return nil }
        let info = p11Info(ctx)
        guard let last = info.tokens.last, last.surf == w
        else { return nil }
        let term: String = (punct == "?" || punct == "!"
                            || punct == ".")
            ? String(punct!) : "none"
        let verdict = p11Decide(info.tokens.count - 1,
                                tokens: info.tokens,
                                clauseStarts: info.clauseStarts,
                                commaAfter: info.commaAfter,
                                commaBefore: info.commaBefore,
                                commaAt: info.commaAt,
                                prevTerm: info.prevTerm,
                                term: term,
                                terminated: term != "none",
                                punctComma: punct == ",")
        guard case .fire(let acc) = verdict else { return nil }
        p11StashedFrameKey = p11FrameKey(
            fw: fw, prev1: prev.last,
            nclass: term != "none" ? p8Class1(nil) : "NEXT")
        return patternCapitalise(acc, like: w)
    }

    /// Pattern 11's retro: the sentence's first
    /// undecided diacritic candidate re-judged
    /// with the lookahead now typed.
    private func pattern11Retro(typed w: String, punct: Character?)
        -> (original: String, corrected: String, frameKey: String,
            diaryTyped: String, diaryFinal: String,
            prevIsCandidate: Bool)? {
        guard let ctx = textDocumentProxy.documentContextBeforeInput,
              ctx.hasSuffix(w) else { return nil }
        let info = p11Info(ctx)
        guard info.tokens.count >= 2,
              info.tokens.last?.surf == w else { return nil }
        let term: String = (punct == "?" || punct == "!"
                            || punct == ".")
            ? String(punct!) : "none"
        for i in 0..<(info.tokens.count - 1) {
            let verdict = p11Decide(i, tokens: info.tokens,
                                    clauseStarts: info.clauseStarts,
                                    commaAfter: info.commaAfter,
                                    commaBefore: info.commaBefore,
                                    commaAt: info.commaAt,
                                    prevTerm: info.prevTerm,
                                    term: term,
                                    terminated: term != "none",
                                    punctComma: false)
            switch verdict {
            case .wait:
                return nil
            case .silent:
                continue
            case .fire(let acc):
                let tok = info.tokens[i]
                let surface = patternCapitalise(acc, like: tok.surf)
                let chars = Array(ctx)
                let suffix = String(chars[tok.end...])
                for _ in 0..<(chars.count - tok.start) {
                    textDocumentProxy.deleteBackward()
                }
                textDocumentProxy.insertText(surface + suffix)
                localWord = w
                let nclass = p8Class1(info.tokens[i + 1].fold)
                return (original: tok.surf + suffix,
                        corrected: surface + suffix,
                        frameKey: p11FrameKey(
                            fw: tok.fold,
                            prev1: i > 0 ? info.tokens[i - 1].fold : nil,
                            nclass: nclass),
                        diaryTyped: tok.surf, diaryFinal: surface,
                        prevIsCandidate: i == info.tokens.count - 2)
            }
        }
        return nil
    }


    // MARK: - v0.79i: pattern 12 (ES-15 adjective agreement)

    /// Pattern 12 (LABLOG entry #55, experiments55b11's
    /// ship rule v2): a typed adjective disagreeing in
    /// gender or number with its frame swaps to the
    /// agreeing sibling — only where bigram fit
    /// separates the agreeing form from the typed one
    /// (frame-only agreement priced too weak, raw
    /// p.78-.93; fit-gated p.9990). Frames: A1 det+noun
    /// +adj, A1c det+noun+adj+adj, A2 noun+adj, A3
    /// adj+noun, A4pron/A4noun/A4impl copula frames,
    /// A5 article+adj ellipsis. Read-tracking: the
    /// gate reads the NEXT token (list/vocative/verbish
    /// guards), so the forward road fires only when
    /// the terminator makes END real; otherwise the
    /// N+1 retro decides with the next word typed, and
    /// the sentence-end sweep re-judges terminated.
    /// PT channel; frame blacklist via p12FrameKey.
    private struct P12Judge {
        var frame: String
        var agreeForm: String
        var fitprev: String?
        var detprev: String?
        var nounprev: String?
        var strong: Bool
        var evTot: Int? = nil
        var evRatio: Double? = nil
        var evPron: String? = nil
        var stem: String
        var kind: String
        var fg: String
        var fn: String
    }

    private enum P12Verdict { case fire(String), silent, wait }

    private var p12StashedFrameKey: String? = nil

    private func p12FrameKey(fw: String, prev1: String?, frame: String) -> String {
        "p12\u{1}" + fw + "\u{1}" + (prev1 ?? "") + "\u{1}" + frame
    }

    private func p12Blocked(fw: String, prev1: String?, frame: String?) -> Bool {
        if patternBlacklist.contains((prev1 ?? "") + "\u{1}" + fw) { return true }
        let prefix = "p12\u{1}" + fw + "\u{1}" + (prev1 ?? "") + "\u{1}"
        if let frame {
            return patternBlacklist.contains(prefix + frame)
                || patternBlacklist.contains(prefix + "NEXT")
        }
        return patternBlacklist.contains(where: { $0.hasPrefix(prefix) })
    }

    /// The lab's fam_form: the family's surface fold
    /// for (gender, number).
    private func p12FamForm(stem: String, kind: String, g: String, n: String) -> String {
        if kind == "oa" {
            switch (g, n) {
            case ("m", "sg"): return stem + "o"
            case ("f", "sg"): return stem + "a"
            case ("m", "pl"): return stem + "os"
            default: return stem + "as"
            }
        }
        if kind == "e" { return stem + (n == "sg" ? "e" : "es") }
        if n == "sg" {
            if stem.hasSuffix("c"), foldedESSet.contains(String(stem.dropLast()) + "z") {
                return String(stem.dropLast()) + "z"
            }
            return stem
        }
        return stem + "es"
    }

    /// The lab's noun_gn: (gender, number, evidence)
    /// for a fold, -ción/-sión resolved by suffix,
    /// plurals by singular fallback.
    private func p12NounGN(_ fw: String) -> (g: String, n: String, tot: Int, ratio: Double)? {
        if fw.hasSuffix("cion") || fw.hasSuffix("sion") {
            return ("f", "sg", 999, 9.0)
        }
        if fw.hasSuffix("ciones") || fw.hasSuffix("siones") {
            return ("f", "pl", 999, 9.0)
        }
        guard let g = BigramData.p12NounG[fw] else {
            if fw.hasSuffix("s") {
                for cand in [String(fw.dropLast()), String(fw.dropLast(2))] {
                    if let gg = BigramData.p12NounG[cand] {
                        return (gg.g, "pl", gg.tot, gg.ratio)
                    }
                }
            }
            return nil
        }
        let n = BigramData.p12NounN[fw] ?? (fw.hasSuffix("s") ? "pl" : "sg")
        return (g.g, n, g.tot, g.ratio)
    }

    /// The lab's verbish: a finite verb form by
    /// infinitive derivation (morphVerbFolds + the
    /// irregular set + stem variants with rank <=
    /// 60,000).
    private func p12Verbish(_ w: String) -> Bool {
        if BigramData.morphVerbFolds.contains(w) || BigramData.p12IrregVerb.contains(w) {
            return true
        }
        var cands: Set<String> = [w]
        for cut in [1, 2, 3] where w.count > cut + 2 {
            cands.insert(String(w.dropLast(cut)))
        }
        var stems: Set<String> = []
        for c in cands {
            stems.insert(c)
            if let r = c.range(of: "i") {
                stems.insert(c.replacingCharacters(in: r, with: "e"))
            }
            if let r = c.range(of: "ie") {
                stems.insert(c.replacingCharacters(in: r, with: "e"))
            }
            if let r = c.range(of: "ue") {
                stems.insert(c.replacingCharacters(in: r, with: "o"))
            }
            if c.hasSuffix("g") { stems.insert(String(c.dropLast())) }
        }
        for s in stems {
            for suf in ["ar", "er", "ir"] {
                let inf = s + suf
                if foldedESSet.contains(inf), (pairRankES[inf] ?? Int.max) <= 60000 {
                    return true
                }
            }
        }
        return false
    }

    /// The lab's judge: the frame deciding token i's
    /// (gender, number), or nil.
    private func p12Judge(_ i: Int, folds: [String]) -> P12Judge? {
        let fw = folds[i]
        guard let fam = BigramData.p12Fam[fw] else { return nil }
        var frame: String? = nil
        var fg: String? = nil
        var fn: String? = nil
        var fitprev: String? = nil
        var detprev: String? = nil
        var nounprev: String? = nil
        var evTot: Int? = nil
        var evRatio: Double? = nil
        var evPron: String? = nil
        if i >= 2, let dg = BigramData.p12DetGN[folds[i - 2]],
           BigramData.p12DetGN[folds[i - 1]] == nil,
           BigramData.p12Fam[folds[i - 1]] == nil,
           let ng = p12NounGN(folds[i - 1]) {
            fg = BigramData.p12ElF.contains(folds[i - 1]) ? "f"
                : (dg.g != "?" ? dg.g : ng.g)
            frame = "A1"; fn = dg.n
            fitprev = folds[i - 1]; detprev = folds[i - 2]
            nounprev = folds[i - 1]
            evTot = ng.tot; evRatio = ng.ratio
        }
        if frame == nil, i >= 3, let dg = BigramData.p12DetGN[folds[i - 3]],
           BigramData.p12Fam[folds[i - 1]] != nil,
           BigramData.p12Fam[folds[i - 2]] == nil,
           !p12Verbish(folds[i - 2]),
           !(BigramData.p12NounG[folds[i - 1]].map {
               $0.tot >= 500 && $0.g != "?" && $0.g != dg.g
           } ?? false),
           let ng = p12NounGN(folds[i - 2]) {
            fg = BigramData.p12ElF.contains(folds[i - 2]) ? "f"
                : (dg.g != "?" ? dg.g : ng.g)
            frame = "A1c"; fn = dg.n
            fitprev = folds[i - 1]; detprev = folds[i - 3]
            nounprev = folds[i - 2]
            evTot = ng.tot; evRatio = ng.ratio
        }
        if frame == nil, i >= 1, BigramData.p12Articles.contains(folds[i - 1]),
           let dg = BigramData.p12DetGN[folds[i - 1]] {
            frame = "A5"; fg = dg.g; fn = dg.n
            fitprev = folds[i - 1]
        }
        if frame == nil, i >= 1, let cop = BigramData.p12CopulaPN[folds[i - 1]] {
            var j = i - 2
            while j >= 0 && ["muy", "tan", "mas", "menos", "ya", "no"].contains(folds[j]) {
                j -= 1
            }
            if j >= 0, let pr = BigramData.p12PronPGN[folds[j]] {
                if pr.n == cop.n && cop.pers.contains(pr.pers) {
                    frame = "A4pron"; fg = pr.g; fn = pr.n
                    fitprev = folds[i - 1]
                    evPron = folds[j]
                }
            } else if j >= 0, cop.pers.contains(3), cop.pers != [1], cop.pers != [2] {
                var h = j
                var ok = p12NounGN(folds[j]) != nil || BigramData.p12Fam[folds[j]] != nil
                while ok && h - 1 >= 0
                        && (BigramData.p12Fam[folds[h - 1]] != nil
                            || p12NounGN(folds[h - 1]) != nil) {
                    h -= 1
                    if folds[h] == "que" { ok = false; break }
                    if BigramData.p12DetGN[folds[h]] != nil { h += 1; break }
                }
                j = h
                if ok, let ng = p12NounGN(folds[j]),
                   ng.n == cop.n, ng.g != "?",
                   (pairRankES[folds[j]] ?? Int.max) <= 40000,
                   !BigramData.p12Function.contains(folds[j]) {
                    var k = j - 1
                    while k >= 0 && (BigramData.p12DetGN[folds[k]] != nil
                                     || BigramData.p12Fam[folds[k]] != nil) {
                        k -= 1
                    }
                    let prevNP = k >= 0 ? folds[k] : "START"
                    let collectives: Set<String> = ["gente", "persona", "pueblo",
                        "familia", "equipo", "grupo", "multitud", "pareja",
                        "victima", "personaje"]
                    let openers: Set<String> = ["START", "y", "pero", "que",
                        "cuando", "si", "porque", "entonces", "pues", "como",
                        "aunque", "mientras", "ya", "no", "tambien", "ahora",
                        "hoy", "ayer", "luego"]
                    if !collectives.contains(folds[j]) && openers.contains(prevNP) {
                        frame = "A4noun"; fg = ng.g; fn = ng.n
                        evTot = ng.tot; evRatio = ng.ratio
                        fitprev = folds[i - 1]
                        nounprev = folds[j]
                    }
                }
            }
        }
        if frame == nil, i >= 1, let cop = BigramData.p12CopulaPN[folds[i - 1]] {
            frame = "A4impl"; fg = "?"; fn = cop.n
            fitprev = folds[i - 1]
        }
        if frame == nil, i >= 1,
           BigramData.p12DetGN[folds[i - 1]] == nil,
           BigramData.p12Fam[folds[i - 1]] == nil,
           !BigramData.p12Function.contains(folds[i - 1]),
           !["recien", "ya", "no"].contains(folds[i - 1]),
           !p12Verbish(folds[i - 1]),
           (pairRankES[folds[i - 1]] ?? Int.max) <= 40000 {
            var h = i - 1
            while h - 1 >= 0 && p12NounGN(folds[h - 1]) != nil
                    && BigramData.p12DetGN[folds[h - 1]] == nil {
                h -= 1
            }
            let timeNouns: Set<String> = ["ano", "anos", "dia", "dias",
                "hora", "horas", "vez", "veces", "tiempo", "mes",
                "meses", "semana", "semanas", "minuto", "minutos",
                "segundo", "segundos"]
            if let ng = p12NounGN(folds[h]), ng.g != "?",
               !timeNouns.contains(folds[h]) {
                frame = "A2"; fg = ng.g; fn = ng.n
                evTot = ng.tot; evRatio = ng.ratio
                fitprev = folds[i - 1]
                nounprev = folds[h]
            }
        }
        if frame == nil, i + 1 < folds.count,
           BigramData.p12Fam[folds[i + 1]] == nil,
           (pairRankES[folds[i + 1]] ?? Int.max) <= 40000,
           let ng = p12NounGN(folds[i + 1]), ng.g != "?" {
            frame = "A3"; fg = ng.g; fn = ng.n
            evTot = ng.tot; evRatio = ng.ratio
            fitprev = folds[i + 1]
            nounprev = folds[i + 1]
        }
        guard let frame, let fg, let fn else { return nil }
        if fg == "?" && fam.kind == "oa" { return nil }
        let strong = (evTot ?? 0) >= 50 && (evRatio ?? 0) >= 4
        let agree = p12FamForm(stem: fam.stem, kind: fam.kind,
                               g: fg != "?" ? fg : fam.g, n: fn)
        return P12Judge(frame: frame, agreeForm: agree, fitprev: fitprev,
                        detprev: detprev, nounprev: nounprev, strong: strong,
                        evTot: evTot, evRatio: evRatio, evPron: evPron,
                        stem: fam.stem, kind: fam.kind, fg: fg, fn: fn)
    }

    /// The lab's gate guards (solo adverb, comma
    /// vocative, list/next-noun, verbish-next),
    /// shared by the gate's fit roads and the
    /// licensor road (v0.81i, LABLOG entry #57).
    private func p12GateGuards(_ i: Int, folds: [String],
                               judge j: P12Judge, variant: String,
                               commaBefore: Set<Int>) -> Bool {
        let fw = folds[i]
        let nxt = i + 1 < folds.count ? folds[i + 1] : "END"
        if j.stem == "sol" && (BigramData.p12Clitics.contains(nxt)
                               || nxt == "que" || p12Verbish(nxt)) {
            return false
        }
        if commaBefore.contains(i) { return false }
        if BigramData.p12Fam[nxt] != nil { return false }
        if ["A1", "A1c", "A2", "A5"].contains(j.frame), i + 1 < folds.count,
           p12NounGN(nxt) != nil, (pairRankES[nxt] ?? Int.max) <= 20000 {
            return false
        }
        if i + 1 < folds.count, let ng = p12NounGN(folds[i + 1]) {
            let tg = variant == "gflip" ? (j.fg == "m" ? "f" : "m")
                : (BigramData.p12Fam[fw]?.g ?? "?")
            let tn = variant == "gflip" ? j.fn : (j.fn == "sg" ? "pl" : "sg")
            if ng.g != "?" && ng.g == tg && ng.n == tn { return false }
        }
        if p12Verbish(fw) && ["muy", "tan", "demasiado", "mas", "menos"].contains(nxt) {
            return false
        }
        let metaVerbish = BigramData.p12FamMeta[j.stem]?.verbish ?? false
        if metaVerbish {
            if ["a", "de", "en", "con", "por", "para", "que",
                "porque", "cuando", "si"].contains(nxt) { return false }
            if BigramData.p12DetGN[nxt] != nil { return false }
            if BigramData.p12Clitics.contains(nxt) { return false }
            if ["y", "o", "primero", "despues", "luego", "cada"].contains(nxt) {
                return false
            }
            if p12Verbish(nxt) { return false }
        }
        return true
    }

    /// v0.81i (LABLOG entry #57): plural-subject
    /// evidence for the licensor road — a plural
    /// copula form, a plural subject pronoun, or
    /// a plural subject noun.
    private func p12Licensor(_ i: Int, folds: [String],
                             judge j: P12Judge) -> Bool {
        let plCop: Set<String> = ["son", "estan", "eran", "estaban",
            "fueron", "seran", "estaran", "sean", "esten",
            "somos", "estamos"]
        if i >= 1, plCop.contains(folds[i - 1]) { return true }
        if j.frame == "A4pron", let ev = j.evPron,
           ["ellos", "ellas", "nosotros", "nosotras",
            "vosotros"].contains(ev) {
            return true
        }
        if j.frame == "A4noun", let np = j.nounprev {
            if p12NounGN(np)?.n == "pl" { return true }
            if np.hasSuffix("s") { return true }
        }
        return false
    }

    /// v0.81i (LABLOG entry #57): the licensor
    /// retro road — A4 number flips the fit gate
    /// blocks (af < 10 or af < 10*tf) fire when
    /// plural-subject evidence stands behind them
    /// and the agreeing form's fit clears af >= 5
    /// and af >= 2*tf, behind the gate's guards
    /// plus the licensor's own next-token guards
    /// (next is not que, not de, not a noun; the
    /// typed form is not a strong noun). Retro
    /// and sweep only: forward, the same evidence
    /// priced below the bar. R1,090/W4 p.9963.
    /// "los ninos son bajo" stays silent (fit
    /// son->bajos 10 vs son->bajo 11 — the
    /// preposition pollutes the typed fit).
    private func p12LicensorRoad(_ i: Int, folds: [String],
                                 judge j: P12Judge, variant: String,
                                 af: Int, tf: Int,
                                 commaBefore: Set<Int>) -> Bool {
        guard variant == "nflip",
              ["A4pron", "A4noun", "A4impl"].contains(j.frame)
        else { return false }
        guard p12GateGuards(i, folds: folds, judge: j,
                            variant: variant,
                            commaBefore: commaBefore) else { return false }
        guard p12Licensor(i, folds: folds, judge: j) else { return false }
        guard af >= 5 && af >= 2 * max(tf, 1) else { return false }
        let nxt = i + 1 < folds.count ? folds[i + 1] : "END"
        if nxt == "que" || nxt == "de" { return false }
        if i + 1 < folds.count, p12NounGN(nxt) != nil,
           (pairRankES[nxt] ?? Int.max) <= 20000 {
            return false
        }
        if let ng = BigramData.p12NounG[folds[i]], ng.tot >= 300 {
            return false
        }
        return true
    }

    /// The lab's gate: guards first (solo adverb,
    /// comma vocative, list/next-noun, verbish-next),
    /// then the frame's fit roads.
    private func p12Gate(_ i: Int, folds: [String], judge j: P12Judge,
                         variant: String, af: Int, tf: Int, daf: Int,
                         dtf: Int, naf: Int, ntf: Int,
                         commaBefore: Set<Int>) -> Bool {
        guard p12GateGuards(i, folds: folds, judge: j,
                            variant: variant,
                            commaBefore: commaBefore) else { return false }
        let fw = folds[i]
        let nxt = i + 1 < folds.count ? folds[i + 1] : "END"
        let persondom = BigramData.p12FamMeta[j.stem]?.persondom ?? false
        switch j.frame {
        case "A1", "A1c":
            if af >= 5 && tf == 0 { return true }
            if daf >= 10 && dtf == 0 && daf >= 10 * max(tf, 1) && !persondom {
                return true
            }
            if af >= 3 && daf >= 3 && tf == 0 && dtf <= 2
                && af + daf >= 7 && !persondom {
                return true
            }
            return false
        case "A2", "A3", "A5":
            return af >= 5 && tf == 0
        case "A4pron":
            if variant == "gflip" {
                if ["necesari", "posibl", "important",
                    "imposibl", "urgent"].contains(j.stem) { return false }
                guard let ev = j.evPron,
                      ["el", "ella", "ellos", "ellas"].contains(ev) else { return false }
                var jj = i - 2
                while jj >= 0 && ["muy", "tan", "mas", "menos", "ya",
                                  "no", "bien", "mal"].contains(folds[jj]) {
                    jj -= 1
                }
                if jj >= 1 && BigramData.p12Preps.contains(folds[jj - 1]) {
                    return false
                }
                if nxt == "lo" || nxt == "que" { return false }
                if j.stem == "sol" {
                    if !["esta", "estan", "estaba", "estaban",
                         "estoy", "estas", "estamos"].contains(folds[i - 1]) {
                        return false
                    }
                    if BigramData.p12DetGN[nxt] != nil { return false }
                }
                if j.stem == "medi" && BigramData.p12Fam[nxt] != nil { return false }
                let justNext: Set<String> = BigramData.p12Preps.union(
                    ["alli", "aqui", "ahi", "aca", "alla", "detras",
                     "delante", "encima", "debajo"])
                if j.stem == "just" && justNext.contains(nxt) { return false }
                let tg2 = BigramData.p12Fam[fw]?.g ?? "?"
                if (nxt == "de" || nxt == "a"),
                   let ng = BigramData.p12NounG[fw], ng.g == tg2 {
                    return false
                }
                if j.stem == "baj" && (BigramData.p12DetGN[nxt] != nil
                                       || p12NounGN(nxt) != nil) {
                    return false
                }
                if jj >= 2 && folds[jj - 1] == "o"
                    && BigramData.p12PronPGN[folds[jj - 2]] != nil {
                    return false
                }
                if i + 1 < folds.count, let ng = p12NounGN(folds[i + 1]),
                   ng.g != "?" && ng.g != j.fg {
                    return false
                }
                return true
            }
            return af >= 10 && af >= 10 * max(tf, 1)
        case "A4noun":
            if variant == "gflip" {
                let justNext: Set<String> = BigramData.p12Preps.union(
                    ["alli", "aqui", "ahi", "aca", "alla", "detras",
                     "delante", "encima", "debajo"])
                if j.stem == "just" && justNext.contains(nxt) { return false }
                if commaBefore.contains(i - 1) { return false }
                var sj = i - 2
                while sj >= 0 && ["muy", "tan", "mas", "menos",
                                  "ya", "no"].contains(folds[sj]) {
                    sj -= 1
                }
                if sj >= 1 && folds[sj - 1] == "que" { return false }
                if ["necesari", "posibl", "important",
                    "imposibl", "urgent"].contains(j.stem) { return false }
                let tg3 = j.fg == "m" ? "f" : "m"
                if let ng = BigramData.p12NounG[fw], ng.g == tg3, ng.tot >= 300 {
                    return false
                }
                if j.strong && naf >= 3 && ntf <= 2 && naf >= 5 * max(ntf, 1) {
                    return true
                }
                return (j.evTot ?? 0) >= 1000 && (j.evRatio ?? 0) >= 20
            }
            return af >= 10 && af >= 10 * max(tf, 1)
        case "A4impl":
            return variant == "nflip" && af >= 10 && af >= 10 * max(tf, 1)
        default:
            return false
        }
    }

    /// The lab's evaluate: fit counts for the typed
    /// and agreeing forms on every road the gate reads.
    private func p12Evaluate(_ i: Int, folds: [String], judge j: P12Judge)
        -> (af: Int, tf: Int, daf: Int, dtf: Int, naf: Int, ntf: Int) {
        let fw = folds[i]
        let af: Int, tf: Int
        if j.frame == "A3" {
            tf = BigramData.agreeFitCount(fw, j.fitprev ?? "")
            af = BigramData.agreeFitCount(j.agreeForm, j.fitprev ?? "")
        } else {
            tf = BigramData.agreeFitCount(j.fitprev ?? "", fw)
            af = BigramData.agreeFitCount(j.fitprev ?? "", j.agreeForm)
        }
        let daf = j.detprev.map { BigramData.agreeFitCount($0, j.agreeForm) } ?? 0
        let dtf = j.detprev.map { BigramData.agreeFitCount($0, fw) } ?? 0
        var naf = 0, ntf = 0
        if let np = j.nounprev {
            if j.frame == "A3" {
                ntf = BigramData.agreeFitCount(fw, np)
                naf = BigramData.agreeFitCount(j.agreeForm, np)
            } else {
                ntf = BigramData.agreeFitCount(np, fw)
                naf = BigramData.agreeFitCount(np, j.agreeForm)
            }
        }
        return (af, tf, daf, dtf, naf, ntf)
    }

    /// v0.80i (LABLOG entry #56): the forward road's
    /// gate — the b11 judge+gate on context truncated
    /// at the adjective (nxt reads END), behind the
    /// forward eligibility exclusions: frames {A1,
    /// A2, A5, A4impl, A4noun-nflip, A4pron-nflip}
    /// (A1c/A3/A4 gflips stay retro — their nxt
    /// guards are load-bearing), verbishMeta and sol
    /// stems out, the verb-paradigm exclusion scoped
    /// to the attributive frames (A4 predicatives
    /// exempt: after a copula the verb reading is
    /// ungrammatical), the A2 de-guard, and A1's
    /// roads trimmed to noun + combined (the det
    /// road stays retro-only). Forward R835,329/
    /// W174 p.9998; combined with the retro
    /// R1,165,234/W1,066 p.9991.
    private func p12ForwardGate(_ i: Int, folds: [String],
                                judge j: P12Judge, variant: String,
                                commaBefore: Set<Int>) -> Bool {
        if (j.frame == "A4noun" || j.frame == "A4pron")
            && variant != "nflip" { return false }
        guard ["A1", "A2", "A5", "A4impl", "A4noun",
               "A4pron"].contains(j.frame) else { return false }
        // v0.81i (LABLOG entry #57): the A4 copula
        // frames are exempt from the verbishMeta
        // exclusion too — after a copula the verb
        // reading is ungrammatical, the same argument
        // that scoped the paradigm exclusion to the
        // attributive frames. "ellos son alto" was
        // blocked by verbishMeta alone (stem alt,
        // altar 1sg) although judge and gate both
        // passed. Forward R841,613/W181 p.9998.
        let a4Frame = ["A4impl", "A4noun", "A4pron"].contains(j.frame)
        if ((BigramData.p12FamMeta[j.stem]?.verbish ?? false) && !a4Frame)
            || j.stem == "sol" { return false }
        if ["A1", "A2", "A5"].contains(j.frame),
           BigramData.p12VerbForms.contains(folds[i]) {
            return false
        }
        if j.frame == "A2", i >= 2, folds[i - 2] == "de" {
            return false
        }
        let ev = p12Evaluate(i, folds: folds, judge: j)
        guard p12Gate(i, folds: folds, judge: j, variant: variant,
                      af: ev.af, tf: ev.tf, daf: ev.daf, dtf: ev.dtf,
                      naf: ev.naf, ntf: ev.ntf,
                      commaBefore: commaBefore) else { return false }
        if j.frame == "A1" {
            let persondom = BigramData.p12FamMeta[j.stem]?.persondom ?? false
            let nounRoad = ev.af >= 5 && ev.tf == 0
            let combRoad = ev.af >= 3 && ev.daf >= 3 && ev.tf == 0
                && ev.dtf <= 2 && ev.af + ev.daf >= 7 && !persondom
            if !nounRoad && !combRoad { return false }
        }
        return true
    }

    /// One candidate's verdict. nxt is real when a
    /// next token exists or the sentence terminated;
    /// at the adjective's own completion the forward
    /// road (v0.80i, LABLOG entry #56) decides the
    /// eligible frames on the truncated context, and
    /// the rest waits for the retro.
    private func p12Decide(_ i: Int, tokens: [P8Token],
                           commaBefore: Set<Int>,
                           terminated: Bool) -> P12Verdict {
        let folds = tokens.map { $0.fold }
        let fw = folds[i]
        guard let j = p12Judge(i, folds: folds) else { return .silent }
        if j.agreeForm == fw { return .silent }
        guard let fam = BigramData.p12Fam[fw] else { return .silent }
        let variant = (j.kind == "oa" && fam.n == j.fn) ? "gflip" : "nflip"
        let typedForm: String
        if variant == "gflip" {
            typedForm = p12FamForm(stem: j.stem, kind: j.kind,
                                   g: j.fg == "m" ? "f" : "m", n: j.fn)
        } else {
            typedForm = p12FamForm(stem: j.stem, kind: j.kind,
                                   g: j.fg != "?" ? j.fg : fam.g,
                                   n: j.fn == "sg" ? "pl" : "sg")
        }
        if fw != typedForm { return .silent }
        if i + 1 >= folds.count && !terminated {
            // v0.80i (LABLOG entry #56): the forward
            // road — eligible frames decide at the
            // adjective's own completion; a forward
            // refusal still waits for the retro's
            // full gate with the next word typed.
            guard p12ForwardGate(i, folds: folds, judge: j,
                                 variant: variant,
                                 commaBefore: commaBefore)
            else { return .wait }
        } else {
            let ev = p12Evaluate(i, folds: folds, judge: j)
            if !p12Gate(i, folds: folds, judge: j, variant: variant,
                        af: ev.af, tf: ev.tf, daf: ev.daf, dtf: ev.dtf,
                        naf: ev.naf, ntf: ev.ntf,
                        commaBefore: commaBefore) {
                // v0.81i (LABLOG entry #57): the
                // licensor retro road — plural-
                // subject evidence releases the A4
                // number flips the fit gate blocks.
                guard p12LicensorRoad(i, folds: folds, judge: j,
                                      variant: variant,
                                      af: ev.af, tf: ev.tf,
                                      commaBefore: commaBefore)
                else { return .silent }
            }
        }
        let prev1 = i > 0 ? folds[i - 1] : nil
        if p12Blocked(fw: fw, prev1: prev1, frame: j.frame) { return .silent }
        let surface = pairRankES[j.agreeForm].map { WordLists.es[$0] } ?? j.agreeForm
        return .fire(patternCapitalise(surface, like: tokens[i].surf))
    }

    /// Pattern 12's forward road: the eligible frames
    /// decide at the adjective's own completion
    /// (v0.80i, LABLOG entry #56); the rest defers to
    /// the retro, and a terminator makes every frame
    /// decidable through the full gate.
    private func pattern12Forward(prev: [String], typed w: String,
                                  punct: Character?) -> String? {
        p12StashedFrameKey = nil
        let fw = fold(w)
        guard BigramData.p12Fam[fw] != nil else { return nil }
        guard let ctx = textDocumentProxy.documentContextBeforeInput,
              ctx.hasSuffix(w) else { return nil }
        let info = p11Info(ctx)
        guard let last = info.tokens.last, last.surf == w else { return nil }
        let terminated = punct == "." || punct == "?" || punct == "!"
        let verdict = p12Decide(info.tokens.count - 1, tokens: info.tokens,
                                commaBefore: info.commaBefore,
                                terminated: terminated)
        guard case .fire(let surface) = verdict else { return nil }
        if let j = p12Judge(info.tokens.count - 1,
                            folds: info.tokens.map { $0.fold }) {
            p12StashedFrameKey = p12FrameKey(fw: fw, prev1: prev.last,
                                             frame: j.frame)
        }
        return surface
    }

    /// v0.80i (LABLOG entry #56): the bkanco
    /// agreement rescue — ED's margin refusal whose
    /// best candidate f is an adjective-family form
    /// beating the runner-up by >= 2.0, where the
    /// frame demands a flip and the forward gate
    /// passes on f: the frame fit is the tie-break
    /// evidence ED lacked (casa+blanca 313 vs
    /// casa+banco 0), so the agreeing sibling fires
    /// directly. A2 requires the adjacent strong
    /// head; A5 is excluded. R-bench 6,146 right /
    /// 30 other; W-bench 0/258,952; diary guard
    /// exactly bkanco>blanca. Channel PT with the
    /// p12 frame key (undo blacklists the frame).
    private func p12AgreementRescue(for w: String,
                                    outcome v: EDOutcome) -> String? {
        guard v.gap >= 2.0, let f = v.winnerFold,
              let fam = BigramData.p12Fam[f] else { return nil }
        guard let ctx = textDocumentProxy.documentContextBeforeInput,
              ctx.hasSuffix(w) else { return nil }
        let info = p11Info(ctx)
        guard let last = info.tokens.last, last.surf == w else { return nil }
        let i = info.tokens.count - 1
        var folds = info.tokens.map { $0.fold }
        folds[i] = f
        guard let j = p12Judge(i, folds: folds),
              j.agreeForm != f else { return nil }
        if j.frame == "A5" { return nil }
        if j.frame == "A2",
           !(j.strong && i >= 1 && j.nounprev == folds[i - 1]) {
            return nil
        }
        let variant = (j.kind == "oa" && fam.n == j.fn) ? "gflip" : "nflip"
        guard p12ForwardGate(i, folds: folds, judge: j,
                             variant: variant,
                             commaBefore: info.commaBefore)
        else { return nil }
        let prev1 = i > 0 ? folds[i - 1] : nil
        if p12Blocked(fw: f, prev1: prev1, frame: j.frame) { return nil }
        p12StashedFrameKey = p12FrameKey(fw: f, prev1: prev1,
                                         frame: j.frame)
        let surface = pairRankES[j.agreeForm].map { WordLists.es[$0] } ?? j.agreeForm
        return patternCapitalise(surface, like: w)
    }

    /// Pattern 12's retro: the sentence's first
    /// disagreeing adjective re-judged with the next
    /// word typed (A3's noun included).
    private func pattern12Retro(typed w: String, punct: Character?)
        -> (original: String, corrected: String, frameKey: String,
            diaryTyped: String, diaryFinal: String,
            prevIsCandidate: Bool)? {
        guard let ctx = textDocumentProxy.documentContextBeforeInput,
              ctx.hasSuffix(w) else { return nil }
        let info = p11Info(ctx)
        guard info.tokens.count >= 2,
              info.tokens.last?.surf == w else { return nil }
        for i in 0..<(info.tokens.count - 1) {
            let verdict = p12Decide(i, tokens: info.tokens,
                                    commaBefore: info.commaBefore,
                                    terminated: false)
            guard case .fire(let surface) = verdict else { continue }
            let tok = info.tokens[i]
            let chars = Array(ctx)
            let suffix = String(chars[tok.end...])
            for _ in 0..<(chars.count - tok.start) {
                textDocumentProxy.deleteBackward()
            }
            textDocumentProxy.insertText(surface + suffix)
            localWord = w
            let j = p12Judge(i, folds: info.tokens.map { $0.fold })
            return (original: tok.surf + suffix,
                    corrected: surface + suffix,
                    frameKey: p12FrameKey(
                        fw: tok.fold,
                        prev1: i > 0 ? info.tokens[i - 1].fold : nil,
                        frame: j?.frame ?? "NEXT"),
                    diaryTyped: tok.surf, diaryFinal: surface,
                    prevIsCandidate: i == info.tokens.count - 2)
        }
        return nil
    }

    /// v0.81i (LABLOG entry #57): the narrative
    /// register judge — a sentence-initial
    /// paradigm twin (fallo class) fires its
    /// preterite when the determiner next lands,
    /// the surface-fit gate separates the
    /// surfaces (ft >= 5 and ft >= 3*fp: "Fallo
    /// el examen" is narrative, "fallo siempre"
    /// is 1sg present — fold-level fit cannot
    /// separate them, both surfaces share one
    /// fold), and the previous sentence carries
    /// an attested preterite twin surface (the
    /// chain). Exclusions: the closed function
    /// set plus salvo, strong-noun folds. é
    /// R330/W1 p.9970, ó R233/W5 p.9790. An
    /// isolated sentence (no chain) stays
    /// chip-road by design — the paradigm-twin
    /// chip offers the twin.
    private func registerVerdict(tokens: [P8Token],
                                 ctx: String) -> String? {
        guard tokens.count >= 2 else { return nil }
        let tok0 = tokens[0]
        let fw = tok0.fold
        guard let twin = BigramData.paradigmTwin[fw] else { return nil }
        let capTwin = twin.prefix(1).uppercased() + twin.dropFirst()
        guard tok0.surf != twin, tok0.surf != capTwin else { return nil }
        guard !BigramData.regExclusions.contains(fw) else { return nil }
        if let ng = BigramData.p12NounG[fw], ng.tot >= 300 { return nil }
        guard !noCorrect.contains(fw) else { return nil }
        guard !personal.contains(where: { fold($0) == fw }) else { return nil }
        let nxt = tokens[1].fold
        guard BigramData.regDet.contains(nxt) else { return nil }
        guard let sf = BigramData.regSfit[fw + "\u{1}" + nxt],
              sf.ft >= 5, sf.ft >= 3 * max(sf.fp, 1) else { return nil }
        guard tok0.start > 0 else { return nil }
        let chars = Array(ctx)
        // The previous sentence: p8Sentence reads
        // the unterminated tail, so the boundary
        // terminator comes off first or the tail
        // reads empty.
        var prevEnd = tok0.start
        while prevEnd > 0
                && " .?!…¿¡\n".contains(chars[prevEnd - 1]) {
            prevEnd -= 1
        }
        guard prevEnd > 0 else { return nil }
        let prevCtx = String(chars[..<prevEnd])
        let (prevTokens, _, _) = p8Sentence(prevCtx)
        let chained = prevTokens.contains { t in
            guard let tw = BigramData.paradigmTwin[t.fold] else { return false }
            return t.surf == tw
                || t.surf == tw.prefix(1).uppercased() + tw.dropFirst()
        }
        guard chained else { return nil }
        guard !patternBlacklist.contains("reg\u{1}" + fw + "\u{1}" + nxt),
              !patternBlacklist.contains("\u{1}" + fw) else { return nil }
        return patternCapitalise(twin, like: tok0.surf)
    }

    /// The register's retro: the sentence-initial
    /// twin re-judged when its determiner lands
    /// (and at any later completion whose retro
    /// slot is free, as pattern 12's retro does).
    private func narrativeRegisterRetro(typed w: String, punct: Character?)
        -> (original: String, corrected: String, frameKey: String,
            diaryTyped: String, diaryFinal: String,
            prevIsCandidate: Bool)? {
        guard let ctx = textDocumentProxy.documentContextBeforeInput,
              ctx.hasSuffix(w) else { return nil }
        let info = p11Info(ctx)
        guard info.tokens.count >= 2,
              info.tokens.last?.surf == w else { return nil }
        guard let surface = registerVerdict(tokens: info.tokens,
                                            ctx: ctx) else { return nil }
        let tok = info.tokens[0]
        let chars = Array(ctx)
        let suffix = String(chars[tok.end...])
        for _ in 0..<(chars.count - tok.start) {
            textDocumentProxy.deleteBackward()
        }
        textDocumentProxy.insertText(surface + suffix)
        localWord = w
        return (original: tok.surf + suffix,
                corrected: surface + suffix,
                frameKey: "reg\u{1}" + tok.fold + "\u{1}"
                    + info.tokens[1].fold,
                diaryTyped: tok.surf, diaryFinal: surface,
                prevIsCandidate: info.tokens.count == 2)
    }

    /// v0.81i (LABLOG entry #57): the len-3
    /// deep-junk arbitration — a len-3 typed
    /// form the lists carry only as junk (ES
    /// rank >= 20,000 or absent: mos at 38,116)
    /// is judged over the closed 32-word
    /// function set within edit cost 2.5,
    /// scored by DEEP40 fit on both sides; the
    /// winner fires iff it beats the runner-up
    /// by >= 10 and one side attests >= 10.
    /// p.996-.998, recall .96. The cost gate is
    /// load-bearing: without it los/mas
    /// outscore mis in possessive frames.
    /// "mos libros" -> mis, "mos vamos" -> nos;
    /// "mos no lo cambio" arbitrates to nos
    /// (grammatically valid — undo teaches).
    private func mosJudge(tokens: [P8Token], i: Int) -> String? {
        let tok = tokens[i]
        let fw = tok.fold
        guard fw.count == 3, tok.surf.count == 3 else { return nil }
        guard !BigramData.func32.contains(fw) else { return nil }
        if tok.surf == tok.surf.uppercased(),
           tok.surf != tok.surf.lowercased() { return nil }
        if let r = pairRankES[fw], r < 20000 { return nil }
        guard !noCorrect.contains(fw) else { return nil }
        guard !foldedSeeds.contains(fw) else { return nil }
        guard !personal.contains(where: { fold($0) == fw }) else { return nil }
        for (surface, count) in learned
        where count >= 2 && fold(surface) == fw { return nil }
        let prev = i > 0 ? tokens[i - 1].fold : nil
        let nxt = i + 1 < tokens.count ? tokens[i + 1].fold : nil
        var scored: [(f: String, s: Int, att: Int)] = []
        for f in BigramData.func32 {
            guard let cost = editCostOne(fw, f), cost <= 2.5 else { continue }
            let lp = prev.map { BigramData.deep40Count($0, f) } ?? 0
            let rn = nxt.map { BigramData.deep40Count(f, $0) } ?? 0
            scored.append((f, lp + rn, max(lp, rn)))
        }
        guard let best = scored.max(by: { $0.s < $1.s }) else { return nil }
        let second = scored.filter { $0.f != best.f }
            .map { $0.s }.max() ?? 0
        guard best.s - second >= 10, best.att >= 10 else { return nil }
        let frameKey = "mos\u{1}" + fw + "\u{1}" + (prev ?? "")
            + "\u{1}" + best.f
        guard !patternBlacklist.contains(frameKey),
              !patternBlacklist.contains((prev ?? "") + "\u{1}" + fw)
        else { return nil }
        let surface = pairRankES[best.f].map { WordLists.es[$0] } ?? best.f
        return patternCapitalise(surface, like: tok.surf)
    }

    /// The mos arbitration's retro: the junk
    /// token re-judged with its next word typed;
    /// at the sweep the sentence-final token is
    /// judged too (next reads END, the previous
    /// side alone attests).
    private func mosArbitrationRetro(typed w: String, punct: Character?,
                                     terminated: Bool = false)
        -> (original: String, corrected: String, frameKey: String,
            diaryTyped: String, diaryFinal: String,
            prevIsCandidate: Bool)? {
        guard let ctx = textDocumentProxy.documentContextBeforeInput,
              ctx.hasSuffix(w) else { return nil }
        let info = p11Info(ctx)
        guard info.tokens.count >= 2,
              info.tokens.last?.surf == w else { return nil }
        let last = terminated ? info.tokens.count
            : info.tokens.count - 1
        for i in 0..<last {
            guard let surface = mosJudge(tokens: info.tokens, i: i)
            else { continue }
            let tok = info.tokens[i]
            let chars = Array(ctx)
            let suffix = String(chars[tok.end...])
            for _ in 0..<(chars.count - tok.start) {
                textDocumentProxy.deleteBackward()
            }
            textDocumentProxy.insertText(surface + suffix)
            localWord = w
            return (original: tok.surf + suffix,
                    corrected: surface + suffix,
                    frameKey: "mos\u{1}" + tok.fold + "\u{1}"
                        + (i > 0 ? info.tokens[i - 1].fold : "")
                        + "\u{1}" + fold(surface),
                    diaryTyped: tok.surf, diaryFinal: surface,
                    prevIsCandidate: i == info.tokens.count - 2)
        }
        return nil
    }

    /// v0.77i (LABLOG entry #53): the sentence-
    /// end sweep — the double-space ". " path
    /// and the return key end a sentence
    /// without a terminator keystroke, so the
    /// deferred verdicts (sé, pattern 8,
    /// pattern 9, lock-yield, TF-early) never
    /// got their terminated reading ("no se
    /// que quieres" + double-space stayed
    /// plain). The sweep re-judges the
    /// sentence's candidates terminated=true
    /// before the ". " or newline lands; fires
    /// share one combined undo. Runs only when
    /// the context ends with a letter (the
    /// cursor stands at the sentence's end).
    private func sentenceEndSweep(doubleSpace: Bool) {
        guard prudentEnabled else { return }
        guard let preCtx = textDocumentProxy.documentContextBeforeInput,
              let lastCh = preCtx.last, lastCh.isLetter || lastCh.isNumber
        else { return }
        let (tokens0, _, _) = p8Sentence(preCtx)
        guard let lastTok = tokens0.last else { return }
        let w = lastTok.surf
        var frames: [String] = []
        var forms: [String] = []
        var earliest: Int? = nil
        func noteFire(preCount: Int, originalCount: Int) {
            let start = preCount - originalCount
            earliest = min(earliest ?? start, start)
        }
        // Retros, terminated.
        var pre = textDocumentProxy.documentContextBeforeInput ?? ""
        if let se = seRetro(typed: w, punct: ".", terminated: true) {
            diaryRetroLine(typed: se.diaryTyped, final: se.diaryFinal)
            frames.append(se.frameKey)
            noteFire(preCount: pre.count, originalCount: se.original.count)
        }
        pre = textDocumentProxy.documentContextBeforeInput ?? ""
        if let r8 = pattern8Retro(typed: w, punct: ".") {
            diaryRetroLine(typed: r8.diaryTyped, final: r8.diaryFinal)
            frames.append(r8.frameKey)
            noteFire(preCount: pre.count, originalCount: r8.original.count)
        }
        pre = textDocumentProxy.documentContextBeforeInput ?? ""
        if let r9 = pattern9Retro(typed: w, punct: ".", terminated: true) {
            diaryRetroLine(typed: r9.diaryTyped, final: r9.diaryFinal,
                           kind: r9.joined ? .join : .fix(.pt))
            frames.append(r9.frameKey)
            noteFire(preCount: pre.count, originalCount: r9.original.count)
        }
        pre = textDocumentProxy.documentContextBeforeInput ?? ""
        if let r11 = pattern11Retro(typed: w, punct: ".") {
            diaryRetroLine(typed: r11.diaryTyped, final: r11.diaryFinal)
            frames.append(r11.frameKey)
            noteFire(preCount: pre.count, originalCount: r11.original.count)
        }
        pre = textDocumentProxy.documentContextBeforeInput ?? ""
        if let r12 = pattern12Retro(typed: w, punct: ".") {
            diaryRetroLine(typed: r12.diaryTyped, final: r12.diaryFinal)
            frames.append(r12.frameKey)
            noteFire(preCount: pre.count, originalCount: r12.original.count)
        }
        pre = textDocumentProxy.documentContextBeforeInput ?? ""
        if let rReg = narrativeRegisterRetro(typed: w, punct: ".") {
            diaryRetroLine(typed: rReg.diaryTyped, final: rReg.diaryFinal)
            frames.append(rReg.frameKey)
            noteFire(preCount: pre.count, originalCount: rReg.original.count)
        }
        pre = textDocumentProxy.documentContextBeforeInput ?? ""
        if let ly = lockYieldRetro(typed: w, punct: ".") {
            diaryRetroLine(typed: ly.diaryTyped, final: ly.diaryFinal, kind: .fix(.ed))
            forms.append(ly.fold)
            noteFire(preCount: pre.count, originalCount: ly.original.count)
        }
        pre = textDocumentProxy.documentContextBeforeInput ?? ""
        if let tf = tfEarlyRetro(typed: w, punct: ".", terminated: true) {
            diaryRetroLine(typed: tf.diaryTyped, final: tf.diaryFinal, kind: .fix(.tf))
            forms.append(tf.fold)
            noteFire(preCount: pre.count, originalCount: tf.original.count)
        }
        pre = textDocumentProxy.documentContextBeforeInput ?? ""
        if let rMos = mosArbitrationRetro(typed: w, punct: ".", terminated: true) {
            diaryRetroLine(typed: rMos.diaryTyped, final: rMos.diaryFinal,
                           kind: .fix(.sh))
            frames.append(rMos.frameKey)
            noteFire(preCount: pre.count, originalCount: rMos.original.count)
        }
        // The last word's own deferred verdicts,
        // terminated.
        func lastWordSwap(_ fixed: String, typedSurf: String) {
            let preCount = (textDocumentProxy.documentContextBeforeInput ?? "").count
            for _ in 0..<typedSurf.count { textDocumentProxy.deleteBackward() }
            textDocumentProxy.insertText(fixed)
            noteFire(preCount: preCount, originalCount: typedSurf.count)
        }
        if let ctxNow = textDocumentProxy.documentContextBeforeInput,
           let lastNow = p8Sentence(ctxNow).tokens.last, lastNow.surf == w {
            if let fixed = pattern8Forward(prev: contextFoldedTokens(before: w),
                                           typed: w, punct: ".") {
                diaryRetroLine(typed: w, final: fixed)
                if let fk = p8StashedFrameKey { frames.append(fk); p8StashedFrameKey = nil }
                lastWordSwap(fixed, typedSurf: w)
            } else if let fixed = pattern9Forward(prev: contextFoldedTokens(before: w),
                                                  typed: w, punct: ".") {
                diaryRetroLine(typed: w, final: fixed)
                if let fk = p9StashedFrameKey { frames.append(fk); p9StashedFrameKey = nil }
                lastWordSwap(fixed, typedSurf: w)
            } else if let fixed = pattern11Forward(prev: contextFoldedTokens(before: w),
                                                  typed: w, punct: ".") {
                diaryRetroLine(typed: w, final: fixed)
                if let fk = p11StashedFrameKey { frames.append(fk); p11StashedFrameKey = nil }
                lastWordSwap(fixed, typedSurf: w)
            } else if let fixed = pattern12Forward(prev: contextFoldedTokens(before: w),
                                                  typed: w, punct: ".") {
                diaryRetroLine(typed: w, final: fixed)
                if let fk = p12StashedFrameKey { frames.append(fk); p12StashedFrameKey = nil }
                lastWordSwap(fixed, typedSurf: w)
            } else if let surface = BigramData.tfEarly[fold(w)],
                      !noCorrect.contains(fold(w)),
                      tfEarlyVerdict(typed: w, folded: fold(w),
                                     prevFolds: sentenceFoldsBefore(w),
                                     nextFolds: [], terminated: true) == .fire {
                let fixed = patternCapitalise(surface, like: w)
                diaryRetroLine(typed: w, final: fixed, kind: .fix(.tf))
                forms.append(fold(w))
                lastWordSwap(fixed, typedSurf: w)
            }
        }
        guard let start = earliest,
              let postCtx = textDocumentProxy.documentContextBeforeInput
        else { return }
        let preChars = Array(preCtx), postChars = Array(postCtx)
        guard start < preChars.count, start < postChars.count else { return }
        var original = String(preChars[start...])
        var corrected = String(postChars[start...])
        if doubleSpace {
            // The ". " about to land joins the
            // undo span, so the offer's suffix
            // test reads corrected + " ".
            original += "."
            corrected += "."
        }
        pendingUndo = (original: original, corrected: corrected)
        pendingUndoForms = forms.isEmpty ? nil : forms
        pendingPairKey = nil
        pendingPatternFrame = frames.isEmpty ? nil : frames.joined(separator: "\u{2}")
    }

    /// The retro-?/! tilde at the closing
    /// keystroke: the whole clause is evidence,
    /// so the judge runs terminated. The cursor
    /// trip mirrors performMarkUndo's (land after
    /// the word, swap it, restore by the exact
    /// count, verify) — the v0.75i invariant
    /// holds: the cursor ends after the closing
    /// mark. Returns true when a tilde fired.
    private func pattern8MarkTilde(closing: Character) -> Bool {
        guard let ctx0 = textDocumentProxy.documentContextBeforeInput,
              ctx0.last == closing else { return false }
        var tildes: [(original: String, corrected: String, frameKey: String, tokenIndex: Int)] = []
        var split: (original: String, corrected: String, frameKey: String, tokenIndex: Int)? = nil
        var fired = false
        // One exact-count swap trip: land after
        // the token span, swap it, restore by the
        // exact count (the v0.75i invariant).
        func tripSwap(ctx: String, start: Int, end: Int, insert: String) {
            let endIdx = ctx.index(ctx.startIndex, offsetBy: end)
            let back = ctx[endIdx...].utf16.count
            suppressResync = true
            textDocumentProxy.adjustTextPosition(byCharacterOffset: -back)
            for _ in 0..<(end - start) { textDocumentProxy.deleteBackward() }
            textDocumentProxy.insertText(insert)
            textDocumentProxy.adjustTextPosition(byCharacterOffset: back)
        }
        // (1) v0.77i (LABLOG entry #53): the sé
        // frame at the closing keystroke — its
        // fire lets pattern 8's A2 read the
        // accented prev1Surf in the same trip
        // ("se que quieres?" -> "¿sé qué
        // quieres?").
        if let ctx = textDocumentProxy.documentContextBeforeInput {
            let (tokens, _, _) = p8Sentence(ctx)
            seScan: for i in tokens.indices {
                switch seDecide(i, tokens: tokens, terminated: true) {
                case .wait:
                    break seScan
                case .silent:
                    continue
                case .fire(let acc):
                    let tok = tokens[i]
                    let surface = patternCapitalise(acc, like: tok.surf)
                    tripSwap(ctx: ctx, start: tok.start, end: tok.end, insert: surface)
                    diaryRetroLine(typed: tok.surf, final: surface)
                    tildes.append((original: tok.surf, corrected: surface,
                                   frameKey: "se\u{1}que\u{1}" + (i > 0 ? tokens[i - 1].fold : ""),
                                   tokenIndex: i))
                    fired = true
                }
                if fired { break }
            }
        }
        // (2) Pattern 8's retro-?/! tilde.
        if let ctx = textDocumentProxy.documentContextBeforeInput {
            let (tokens, clauseStarts, openQs) = p8Sentence(ctx)
            var done = false
            for i in tokens.indices {
                let verdict = p8Decide(i, tokens: tokens, clauseStart: clauseStarts,
                                       openQ: openQs, term: closing, terminated: true)
                switch verdict {
                case .wait:
                    done = true
                case .silent:
                    continue
                case .fire(let acc):
                    let tok = tokens[i]
                    let surface = patternCapitalise(acc, like: tok.surf)
                    tripSwap(ctx: ctx, start: tok.start, end: tok.end, insert: surface)
                    diaryRetroLine(typed: tok.surf, final: surface)
                    let nclass = p8Class1(i + 1 < tokens.count ? tokens[i + 1].fold : nil)
                    tildes.append((original: tok.surf, corrected: surface,
                                   frameKey: p8FrameKey(fw: tok.fold,
                                                        prev1: i > 0 ? tokens[i - 1].fold : nil,
                                                        nclass: nclass),
                                   tokenIndex: i))
                    fired = true
                    done = true
                }
                if done { break }
            }
        }
        // (3) v0.77i (LABLOG entry #51): pattern
        // 9's retro-? inside the same trip — the
        // SPLIT/S4/NOUN readings the closing
        // mark decides ("porque no vienes?" ->
        // "¿por qué no vienes?").
        if let ctx = textDocumentProxy.documentContextBeforeInput {
            let (tokens, clauseStarts, openQs) = p8Sentence(ctx)
            for i in tokens.indices {
                let verdict = p9Decide(i, tokens: tokens, clauseStart: clauseStarts,
                                       openQ: openQs, term: closing, terminated: true)
                switch verdict {
                case .wait:
                    break
                case .silent:
                    continue
                case .fire(let repl):
                    let tok = tokens[i]
                    let span = (tok.fold == "por" && i + 1 < tokens.count
                                && tokens[i + 1].fold == "que") ? 2 : 1
                    let surface = patternCapitalise(repl, like: tok.surf)
                    let endTok = tokens[i + span - 1]
                    tripSwap(ctx: ctx, start: tok.start, end: endTok.end, insert: surface)
                    let typedSpan = span == 2 ? tok.surf + " " + tokens[i + 1].surf : tok.surf
                    diaryRetroLine(typed: typedSpan, final: surface,
                                   kind: span == 2 ? .join : .fix(.pt))
                    let nclass = p8Class1(i + span < tokens.count ? tokens[i + span].fold : nil)
                    split = (original: typedSpan, corrected: surface,
                             frameKey: p9FrameKey(fw: tok.fold,
                                                  prev1: i > 0 ? tokens[i - 1].fold : nil,
                                                  nclass: nclass),
                             tokenIndex: i)
                    fired = true
                }
                if split != nil { break }
            }
        }
        // (4) v0.78i (LABLOG entry #54): pattern
        // 11 at the closing keystroke — the
        // diacritic readings the terminator
        // decides ("tu vienes?" -> "¿tú vienes?").
        if let ctx = textDocumentProxy.documentContextBeforeInput {
            let info = p11Info(ctx)
            for i in info.tokens.indices {
                let verdict = p11Decide(i, tokens: info.tokens,
                                        clauseStarts: info.clauseStarts,
                                        commaAfter: info.commaAfter,
                                        commaBefore: info.commaBefore,
                                        commaAt: info.commaAt,
                                        prevTerm: info.prevTerm,
                                        term: String(closing),
                                        terminated: true,
                                        punctComma: false)
                switch verdict {
                case .wait:
                    break
                case .silent:
                    continue
                case .fire(let acc):
                    let tok = info.tokens[i]
                    let surface = patternCapitalise(acc, like: tok.surf)
                    tripSwap(ctx: ctx, start: tok.start, end: tok.end, insert: surface)
                    diaryRetroLine(typed: tok.surf, final: surface)
                    let nclass = p8Class1(i + 1 < info.tokens.count ? info.tokens[i + 1].fold : nil)
                    tildes.append((original: tok.surf, corrected: surface,
                                   frameKey: p11FrameKey(fw: tok.fold,
                                                         prev1: i > 0 ? info.tokens[i - 1].fold : nil,
                                                         nclass: nclass),
                                   tokenIndex: i))
                    fired = true
                }
                if fired { break }
            }
        }
        if fired {
            pendingMarkUndo = (mark: "", placementClass: "", firstWordFold: "",
                               tildes: tildes, split: split, closing: closing)
            verifyCursorAfterMarkTrip(closing: closing)
        }
        return fired
    }

    // MARK: - v0.72i: opening marks (LABLOG #45)

    /// The early-¿ decision (entry #45, mechanism
    /// (c)): a sentence opening with a priced
    /// interrogative frame earns its opening mark
    /// at word 2. Returns the pair-shaped rewrite
    /// or nil; the caller performs it.
    private func markEarlyFrame(final: String, diaryKind: DiaryKind)
        -> (finalText: String, original: String, kind: String,
            w1Typed: String, w1Final: String, w2Final: String)? {
        switch diaryKind {
        case .none, .fix(.tf), .fix(.tp), .fix(.pt): break
        default: return nil
        }
        guard lang != "en" else { return nil }
        guard let w1 = previousWord(before: final) else { return nil }
        let w1f = fold(w1), w2f = fold(final)
        if personal.contains(where: { fold($0) == w1f || fold($0) == w2f }) { return nil }
        if w1.count >= 2, w1 == w1.uppercased() { return nil }
        if final.count >= 2, final == final.uppercased() { return nil }
        // Sentence-start verification: exactly one
        // word token since the last boundary, and
        // it is w1; an existing ¿ refuses.
        let marked = contextMarkedTokens(before: final)
        if marked.contains("¿") { return nil }
        var since: [String] = []
        for t in marked.reversed() {
            if t == "." || t == "?" || t == "!" { break }
            since.append(t)
        }
        since.reverse()
        guard since.count == 1, since[0] == w1f else { return nil }
        let w2c = BigramData.markVerbForms.contains(w2f) ? "verb"
            : (BigramData.markInterrog.contains(w2f) ? "interrog" : "other")
        var kinds: [String] = []
        if BigramData.markW1Fold.contains(w1f) { kinds.append("w1fold") }
        if BigramData.markW2Fold.contains(w1f + "\u{1}" + w2c) {
            kinds.append("w2fold:\(w1f)+\(w2c)")
        }
        if BigramData.markW2Acc.contains(w1.lowercased() + "\u{1}" + w2c) {
            kinds.append("w2acc:\(w1.lowercased())+\(w2c)")
        }
        if BigramData.markPrep2OK.contains(w1f + "\u{1}" + w2f) {
            kinds.append("prep2:\(w1f) \(w2f)")
        }
        if BigramData.markConnOK.contains(w1f + "\u{1}" + w2f) {
            kinds.append("conn:\(w1f) \(w2f)")
        }
        guard let kind = kinds.first(where: {
            !patternBlacklist.contains("mark¿\u{1}" + $0)
        }) else { return nil }
        let w1Interrog = BigramData.markInterrog.contains(w1f)
        var w1Out = w1Interrog ? (BigramData.markAccent[w1f] ?? w1.lowercased())
                               : w1.lowercased()
        w1Out = w1Out.prefix(1).uppercased() + String(w1Out.dropFirst())
        var w2Out = final
        if !w1Interrog, let acc = BigramData.markAccent[w2f] {
            w2Out = patternCapitalise(acc, like: final)
        }
        return (finalText: "¿" + w1Out + " " + w2Out,
                original: w1 + " " + final,
                kind: kind, w1Typed: w1, w1Final: w1Out, w2Final: w2Out)
    }

    /// Mechanism (a) (entry #45): when ? or ! is
    /// typed, the closing mark itself is the
    /// meaning signal — extract the sentence, run
    /// the R6 rank-vote gate, and insert the
    /// opening mark where the question or
    /// exclamation begins (clause-aware for ¿,
    /// sentence start for ¡). The cursor round
    /// trip runs under suppressResync so the
    /// synthetic move cannot re-derive shift or
    /// localWord mid-flight; afterwards both are
    /// re-derived from the document explicitly,
    /// so typing on immediately stays coherent.
    private func retroInsertOpeningMark(closing: Character) {
        guard prudentEnabled, lang != "en" else { return }
        if fieldReturnKeyType == .search || fieldReturnKeyType == .google || fieldReturnKeyType == .yahoo { return }
        guard let ctx0 = textDocumentProxy.documentContextBeforeInput,
              ctx0.last == closing else { return }
        // v0.76i (LABLOG entry #49): pattern 8's
        // retro-?/! tilde runs first, under its own
        // gates — it must fire even when a ¿ already
        // stands (the forward road deferred cuando
        // to this keystroke). v0.77i: the sé frame
        // and pattern 9 ride the same trip; a
        // split changes the sentence's length, so
        // the sentence is extracted AFTER the
        // trip, from the fresh context — placement
        // and counts then read the text as it
        // stands.
        _ = pattern8MarkTilde(closing: closing)
        guard let ctx = textDocumentProxy.documentContextBeforeInput,
              ctx.last == closing else { return }
        let mark = closing == "?" ? "¿" : "¡"
        // Sentence extraction: scan back at most
        // 1000 characters for a boundary; an
        // abbreviation's full stop does not split.
        let body = Array(ctx.dropLast())
        var start = 0
        var found = false
        let scanFloor = max(0, body.count - 1000)
        var i = body.count - 1
        while i >= scanFloor {
            let c = body[i]
            if c == "\n" { start = i + 1; found = true; break }
            if (c == "." || c == "!" || c == "?" || c == "…"),
               i + 1 < body.count, body[i + 1] == " " {
                if c == "." && markAbbreviation(body, dotAt: i) {
                    i -= 1; continue
                }
                start = i + 1; found = true; break
            }
            i -= 1
        }
        if !found {
            if body.count > 1000 { return }
            start = 0
        }
        guard start < body.count else { return }
        let sentenceChars = Array(body[start...])
        let sentence = String(sentenceChars)
        guard sentence.contains(where: { $0.isLetter }) else { return }
        guard !sentence.contains("¿"), !sentence.contains("¡") else { return }
        // The R6 rank-vote gate (entry #45): fire
        // iff es-en >= 2, or es > en with a
        // decisive word (rES <= 1000, rEN > 5000).
        let words = pattern7FoldedTokens(sentence)
        var es = 0, en = 0
        var decisive = false
        for t in words {
            let rES = pairRankES[t] ?? Int.max
            let rEN = pairRankEN[t] ?? Int.max
            if rES < rEN { es += 1 } else if rEN < rES { en += 1 }
            if rES <= 1000 && rEN > 5000 { decisive = true }
        }
        guard (es - en >= 2) || (es > en && decisive) else { return }
        let (pos, cls) = markPlacement(sentenceChars: sentenceChars, mark: mark)
        let firstFold = words.first ?? ""
        let key = mark + "\u{1}" + cls + "\u{1}" + firstFold
        if markBlacklist.contains(key) { return }
        // UTF-16 distance from the placement point
        // to the cursor, computed from the actual
        // context string, never estimated.
        let placementIdx = ctx.index(ctx.startIndex, offsetBy: start + pos)
        let back = ctx[placementIdx...].utf16.count
        suppressResync = true
        textDocumentProxy.adjustTextPosition(byCharacterOffset: -back)
        textDocumentProxy.insertText(mark)
        // v0.75i (LABLOG entry #48): after insertText
        // the cursor already stands past the mark,
        // so exactly `back` characters remain ahead
        // of it — the shipped `back + 1` overshot
        // the document end and the host dropped the
        // restore, stranding the cursor at the
        // sentence start (Brian, 2026-12-08). Restore
        // by the exact count, then verify.
        textDocumentProxy.adjustTextPosition(byCharacterOffset: back)
        pendingMarkUndo = (mark: mark, placementClass: cls, firstWordFold: firstFold,
                           tildes: pendingMarkUndo?.tildes ?? [], split: pendingMarkUndo?.split, closing: closing)
        diaryMarkLine(mark: mark, placementClass: cls, undo: false)
        verifyCursorAfterMarkTrip(closing: closing)
    }

    /// v0.75i (LABLOG entry #48): the mark round
    /// trip's closing invariant — when it ends,
    /// the cursor stands immediately after the
    /// closing mark. The restore above is exact,
    /// but the host applies proxy moves on its
    /// own schedule, so one runloop turn later
    /// this reads the document back: if the
    /// closing mark is still ahead of the cursor,
    /// move forward to just past it. Only then
    /// does suppression lift and localWord/shift
    /// re-derive, so typing on stays coherent
    /// either way the host sequenced the moves.
    private func verifyCursorAfterMarkTrip(closing: Character) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if let before = self.textDocumentProxy.documentContextBeforeInput,
               before.last != closing,
               let after = self.textDocumentProxy.documentContextAfterInput,
               let idx = after.firstIndex(of: closing) {
                let dist = after[...idx].utf16.count
                if dist > 0 {
                    self.textDocumentProxy.adjustTextPosition(byCharacterOffset: dist)
                }
            }
            self.suppressResync = false
            self.localWord = self.currentWord()
            self.recomputeShift()
            self.updateSuggestions()
        }
    }

    private func markAbbreviation(_ body: [Character], dotAt i: Int) -> Bool {
        var j = i - 1
        var word = ""
        while j >= 0 && body[j].isLetter {
            word = String(body[j]) + word
            j -= 1
        }
        if word.count == 1, let f = word.first, f.isUppercase { return true }
        return ["sr", "sra", "dr", "dra", "etc", "ej", "pag"].contains(fold(word))
    }

    /// Placement v4 (entry #45): ¡ always opens
    /// the sentence; ¿ opens where the question
    /// begins — a tag tail, an interrogative
    /// tail, or an interjection pre moves it
    /// mid-sentence, unless the pre itself opens
    /// interrogative, connective, or rhetorical.
    private func markPlacement(sentenceChars s: [Character], mark: String)
        -> (pos: Int, cls: String) {
        func startPos() -> Int {
            var j = 0
            while j < s.count && " \t-—«\"'“”‘’".contains(s[j]) { j += 1 }
            return j
        }
        let sp = startPos()
        if mark == "¡" { return (sp, "start") }
        var ci = -1
        for (idx, c) in s.enumerated() where c == "," || c == ";" || c == "—" { ci = idx }
        if ci <= 0 { return (sp, "start") }
        let pre = pattern7FoldedTokens(String(s[..<ci]))
        let tail = pattern7FoldedTokens(String(s[(ci + 1)...]))
        if tail.isEmpty || pre.isEmpty { return (sp, "start") }
        func mid() -> (Int, String) {
            var j = ci + 1
            while j < s.count && s[j] == " " { j += 1 }
            return (j, "mid")
        }
        if BigramData.markTags.contains(tail.joined(separator: " ")) { return mid() }
        let interrogTail = BigramData.markInterrog.contains(tail[0])
            || (BigramData.markPrep2.contains(tail[0]) && tail.count > 1
                && BigramData.markInterrog.contains(tail[1]))
        if interrogTail {
            if BigramData.markInterrog.contains(pre[0]) { return (sp, "start") }
            if BigramData.markConnect.contains(pre[0]) && pre.count <= 2 { return (sp, "start") }
            if pre[0] == "no" && pre.count >= 2 && BigramData.markVerbForms.contains(pre[1]) {
                return (sp, "start")
            }
            return mid()
        }
        if pre.count <= 2 && BigramData.markInterj.contains(pre[0]) { return mid() }
        return (sp, "start")
    }

    /// The mark undo offer is live only while the
    /// cursor still stands at the closing mark
    /// (trailing spaces allowed, as with the word
    /// undo offer).
    private func markUndoVisible() -> Bool {
        guard let mu = pendingMarkUndo, localWord.isEmpty else { return false }
        guard let ctx = textDocumentProxy.documentContextBeforeInput else { return false }
        var t = ctx
        while t.hasSuffix(" ") { t = String(t.dropLast()) }
        return t.last == mu.closing
    }

    /// One tap on the quoted mark: the mark comes
    /// out and its (mark, placement, first word)
    /// frame is blacklisted — the mark stage's
    /// undo road, mirroring the word undo's.
    private func performMarkUndo() {
        guard let mu = pendingMarkUndo else { return }
        pendingMarkUndo = nil
        if mu.mark != "" {
            diaryMarkLine(mark: mu.mark, placementClass: mu.placementClass, undo: true)
            markBlacklist.insert(mu.mark + "\u{1}" + mu.placementClass + "\u{1}" + mu.firstWordFold)
            UserDefaults.standard.set(Array(markBlacklist), forKey: "bk_mark_blacklist_v1")
        }
        suppressResync = true
        // v0.76i (LABLOG entry #49): a pattern-8
        // tilde that rode this keystroke comes back
        // out with the mark — its frame blacklists
        // in the pattern store, and the word swap
        // runs its own exact-count trip before the
        // mark removal recounts.
        // v0.77i (LABLOG entries #51/#53): the
        // trip's payloads — sé/pattern-8 tildes
        // and a pattern-9 split — come back out
        // with the mark, each frame blacklisted,
        // each swap its own exact-count trip
        // before the mark removal recounts. The
        // split reverts first (it changed the
        // token count the tilde indices read).
        if let sp = mu.split {
            patternBlacklist.insert(sp.frameKey)
            wordStore.set(Array(patternBlacklist), forKey: patternBlacklistKey)
            UserDefaults.standard.set(Array(patternBlacklist), forKey: patternBlacklistKey)
            diaryAct("U \(diaryForm(sp.original))>\(diaryForm(sp.corrected))", undo: true)
            if let ctx = textDocumentProxy.documentContextBeforeInput {
                let (tokens, _, _) = p8Sentence(ctx)
                if sp.corrected.contains(" ") {
                    // A split (porque -> por qué):
                    // the two tokens at tokenIndex
                    // rejoin.
                    if sp.tokenIndex + 1 < tokens.count {
                        let a = tokens[sp.tokenIndex], b = tokens[sp.tokenIndex + 1]
                        if fold(a.surf) == "por" && fold(b.surf) == "que" {
                            let endIdx = ctx.index(ctx.startIndex, offsetBy: b.end)
                            let back = ctx[endIdx...].utf16.count
                            textDocumentProxy.adjustTextPosition(byCharacterOffset: -back)
                            for _ in 0..<(b.end - a.start) { textDocumentProxy.deleteBackward() }
                            textDocumentProxy.insertText(sp.original)
                            textDocumentProxy.adjustTextPosition(byCharacterOffset: back)
                        }
                    }
                } else if sp.tokenIndex < tokens.count {
                    let tok = tokens[sp.tokenIndex]
                    if tok.surf == sp.corrected {
                        let endIdx = ctx.index(ctx.startIndex, offsetBy: tok.end)
                        let back = ctx[endIdx...].utf16.count
                        textDocumentProxy.adjustTextPosition(byCharacterOffset: -back)
                        for _ in 0..<tok.surf.count { textDocumentProxy.deleteBackward() }
                        textDocumentProxy.insertText(sp.original)
                        textDocumentProxy.adjustTextPosition(byCharacterOffset: back)
                    }
                }
            }
        }
        for t in mu.tildes {
            patternBlacklist.insert(t.frameKey)
            wordStore.set(Array(patternBlacklist), forKey: patternBlacklistKey)
            UserDefaults.standard.set(Array(patternBlacklist), forKey: patternBlacklistKey)
            diaryAct("U \(diaryForm(t.original))>\(diaryForm(t.corrected))", undo: true)
            if let ctx = textDocumentProxy.documentContextBeforeInput {
                let (tokens, _, _) = p8Sentence(ctx)
                if t.tokenIndex < tokens.count {
                    let tok = tokens[t.tokenIndex]
                    if tok.surf == t.corrected {
                        let endIdx = ctx.index(ctx.startIndex, offsetBy: tok.end)
                        let back = ctx[endIdx...].utf16.count
                        textDocumentProxy.adjustTextPosition(byCharacterOffset: -back)
                        for _ in 0..<tok.surf.count { textDocumentProxy.deleteBackward() }
                        textDocumentProxy.insertText(t.original)
                        textDocumentProxy.adjustTextPosition(byCharacterOffset: back)
                    }
                }
            }
        }
        if mu.mark != "" {
            guard let ctx = textDocumentProxy.documentContextBeforeInput,
                  let mIdx = ctx.lastIndex(of: Character(mu.mark)) else {
                verifyCursorAfterMarkTrip(closing: mu.closing)
                return
            }
            let back = ctx[mIdx...].utf16.count
            // v0.75i (LABLOG entry #48): land AFTER the
            // mark so deleteBackward removes the mark
            // itself (the shipped -back landed before
            // it, deleting the preceding character),
            // then restore by the exact remaining count
            // and verify, like the insert trip.
            textDocumentProxy.adjustTextPosition(byCharacterOffset: -(back - 1))
            textDocumentProxy.deleteBackward()
            if back > 1 {
                textDocumentProxy.adjustTextPosition(byCharacterOffset: back - 1)
            }
        }
        verifyCursorAfterMarkTrip(closing: mu.closing)
    }

    private func replaceCurrentWord(with fixed: String) {
        for _ in localWord { textDocumentProxy.deleteBackward() }
        textDocumentProxy.insertText(fixed)
        localWord = fixed
    }

    // MARK: - v0.45i: pair fixes (Corrector Lab Phase 2)

    /// v0.45i (Corrector Lab Phase 2 — pair_v3, operating point
    /// C2a, measured in the lab before a line of this shipped):
    /// the single-word corrector never sees two error shapes —
    /// a space that slipped INSIDE a word ("pode os" for
    /// podemos) and a space that never landed BETWEEN words
    /// ("opor" for o por). When a word completes with a space,
    /// pairFix judges the PAIR (previous word, this word)
    /// before autoFix judges the word alone:
    ///   JOIN        prev+word is one dictionary word and the
    ///               frequency evidence is overwhelming
    ///               (score >= 8.0): merge them.
    ///   FUZZY JOIN  prev+word is one edit from a dictionary
    ///               word and wins clearly (>= 6.0, by 1.5):
    ///               merge into that word.
    ///   SPLIT       the word alone is no dictionary word but
    ///               splits into two frequent words (score
    ///               >= -10.0, with a +1.5 prior when both
    ///               halves are everyday words) AND beats the
    ///               best one-edit explanation of the whole
    ///               token by 1.5 — unless a join explains the
    ///               same keystrokes (arbitration).
    /// In the lab this operating point produced ZERO false
    /// joins and ZERO false splits on 400 adversarial
    /// negatives and fixed both of Brian's benchmark cases.
    ///
    /// Score mapping (lab -> here): the lab scores in
    /// log-rank space over the same two word lists —
    /// rank(f) = f's best position across both lists,
    /// rankEff = rank + 1, or 100001 when f is in neither.
    /// pairRank/pairRankEff reproduce that table exactly, so
    /// the lab's thresholds (8.0 / -10.0 / 6.0 / 1.5) carry
    /// over unchanged; they are NOT freqScore points. Edit
    /// prices are editCostOne's — the Phase 1 prices (a
    /// dropped letter 2.6, an extra one 7.2, a swap 5.6,
    /// substitutions by key distance). The one mapping that
    /// is a choice, not an identity: the lab's competition
    /// prices a fix as -log rankEff(fix) - price, seeds and
    /// My Words pinned at rank 50 — kept as-is here.

    /// folded form -> its best (smallest) rank across both
    /// word lists: the lab's RANK table.
    private lazy var pairRank: [String: Int] = {
        var map: [String: Int] = [:]
        for (i, f) in foldedES.enumerated() where map[f] == nil { map[f] = i }
        for (i, f) in foldedEN.enumerated() where map[f] == nil || i < map[f]! { map[f] = i }
        return map
    }()

    private func pairRankEff(_ fw: String) -> Double {
        if let r = pairRank[fw] { return Double(r + 1) }
        return 100001.0
    }

    /// folded form -> its rank in ONE list (first
    /// occurrence — the lab's _rank_map convention). The
    /// split guard below reasons per language, where the
    /// combined pairRank table cannot.
    private lazy var pairRankES: [String: Int] = {
        var map: [String: Int] = [:]
        for (i, f) in foldedES.enumerated() where map[f] == nil { map[f] = i }
        return map
    }()

    private lazy var pairRankEN: [String: Int] = {
        var map: [String: Int] = [:]
        for (i, f) in foldedEN.enumerated() where map[f] == nil { map[f] = i }
        return map
    }()

    /// The context's dominant language, by the lab's
    /// rank vote (experiments15._dominant_lang): every
    /// word token of the current sentence votes for the
    /// list where it sits at the better rank; when the
    /// sentence offers nothing, the previous word alone
    /// votes. nil on a tie or no votes — the guard then
    /// cannot fire.
    /// v0.73i (Corrector Lab Phase 9, LABLOG entry
    /// #46): the ED stage's floored sentence-language
    /// vote (W3D2). The same tokenisation and rank
    /// vote as pairDominantLang — current-sentence
    /// tokens (reset at .?!, ¿ skipped), each voting
    /// for the list where its fold ranks better,
    /// ties abstaining — but floored: the winning
    /// side needs at least 3 votes and a lead of at
    /// least 2 before the ED field conditions on
    /// it, and there is NO previous-word fallback (a
    /// single vote must not decide). The lab's
    /// diary study: W3D2 decides 76.6% of ED
    /// positions, 350 of 351 decisive votes right;
    /// undecided positions keep the shipped field.
    private func edDominantLang(before w: String) -> String? {
        var words: [String] = []
        for t in contextMarkedTokens(before: w) {
            if t == "." || t == "?" || t == "!" { words = [] }
            else if t != "¿" { words.append(t) }
        }
        var es = 0, en = 0
        for t in words {
            let rES = pairRankES[t] ?? Int.max
            let rEN = pairRankEN[t] ?? Int.max
            if rES < rEN { es += 1 } else if rEN < rES { en += 1 }
        }
        if es >= 3 && es - en >= 2 { return "es" }
        if en >= 3 && en - es >= 2 { return "en" }
        return nil
    }

    private func pairDominantLang(before w: String, prev: String?) -> String? {
        var words: [String] = []
        for t in contextMarkedTokens(before: w) {
            if t == "." || t == "?" || t == "!" { words = [] }
            else if t != "¿" { words.append(t) }
        }
        if words.isEmpty, let p = prev { words = [fold(p)] }
        var es = 0, en = 0
        for t in words {
            let rES = pairRankES[t] ?? Int.max
            let rEN = pairRankEN[t] ?? Int.max
            if rES < rEN { es += 1 } else if rEN < rES { en += 1 }
        }
        if es > en { return "es" }
        if en > es { return "en" }
        return nil
    }

    /// v0.49i (Corrector Lab Phase 4, LABLOG entry #15):
    /// split guard (b) — when BOTH halves of the winning
    /// decomposition belong to the OTHER language than
    /// the context's dominant one (each half at rank
    /// <= 3000 there, and better there than in the
    /// dominant list), the token is not a slip between
    /// two of his words, it is a foreign word the
    /// corrector does not know: "mykeys" inside a
    /// Spanish sentence is not "my keys" (my = EN 15 vs
    /// ES 3,419; keys = EN 1,331 vs ES 37,754).
    /// Measured against the full pair bench before
    /// shipping: zero deltas — every aggregate and every
    /// individual decision identical — and it closes
    /// the one false split the benchmark audit found.
    /// When the guard blocks, the split is suppressed
    /// and the join stages decide, exactly as join
    /// arbitration suppresses a split.
    private func pairSplitBlockedByLang(_ info: PairSplitInfo, before w: String, prev: String?) -> Bool {
        guard let dom = pairDominantLang(before: w, prev: prev) else { return false }
        let domRanks = dom == "es" ? pairRankES : pairRankEN
        let otherRanks = dom == "es" ? pairRankEN : pairRankES
        for f in [info.firstFold, info.secondFold] {
            let rOther = otherRanks[f] ?? Int.max
            let rDom = domRanks[f] ?? Int.max
            guard rOther <= 3000, rDom > rOther else { return false }
        }
        return true
    }

    /// Principle #1 at the pair stage: his seed words and My
    /// Words are untouchable on EITHER side of the pair.
    private func pairGuarded(_ fw: String) -> Bool {
        foldedSeeds.contains(fw) || personal.contains { fold($0) == fw }
    }

    /// The word before the just-completed one, read from the
    /// document the same way currentWord() reads his word —
    /// only when exactly one space separates the two.
    private func previousWord(before w: String) -> String? {
        let ctx = textDocumentProxy.documentContextBeforeInput ?? ""
        guard ctx.hasSuffix(w) else { return nil }
        let head = ctx.dropLast(w.count)
        guard head.hasSuffix(" ") else { return nil }
        var prev = ""
        for ch in head.dropLast().reversed() {
            if ch.isLetter { prev.insert(ch, at: prev.startIndex) } else { break }
        }
        return prev.isEmpty ? nil : prev
    }

    /// Every folded form one edit away from fw, by the shape
    /// of the edit from the typist's side (the lab's variant
    /// generation, alphabet a-z): "omission" the candidate is
    /// one letter LONGER (he dropped one), "insertion" one
    /// SHORTER (he typed an extra), "substitution" one letter
    /// different, "transposition" an adjacent pair swapped.
    private func pairVariants(of fw: String, kind: String) -> [String] {
        let chars = Array(fw)
        let alphabet = Array("abcdefghijklmnopqrstuvwxyz")
        var out: [String] = []
        switch kind {
        case "omission":
            for i in 0...chars.count {
                for ch in alphabet {
                    out.append(String(chars[..<i]) + String(ch) + String(chars[i...]))
                }
            }
        case "insertion":
            for i in chars.indices {
                out.append(String(chars[..<i]) + String(chars[(i + 1)...]))
            }
        case "substitution":
            for i in chars.indices {
                for ch in alphabet where ch != chars[i] {
                    var v = chars
                    v[i] = ch
                    out.append(String(v))
                }
            }
        default:   // transposition
            for i in 0..<max(0, chars.count - 1) where chars[i] != chars[i + 1] {
                var v = chars
                v.swapAt(i, i + 1)
                out.append(String(v))
            }
        }
        return out
    }

    /// True when cf is fw with a whole dictionary word cut
    /// off one end (opor -> por cuts "o"). Such a fix does
    /// NOT compete against a split: deleting a word is the
    /// strongest claim a corrector can make, and the split
    /// explains the same letters with nothing deleted (the
    /// letter-conserving competition, the lab's iteration 6
    /// principle — it is what lets "opor" split while
    /// "vigilano" stays whole for its one-edit fix).
    private func pairIsWordDeletion(_ fw: String, _ cf: String) -> Bool {
        guard cf.count < fw.count else { return false }
        if fw.hasSuffix(cf) {
            let cut = String(fw.dropLast(cf.count))
            if foldedESSet.contains(cut) || foldedENSet.contains(cut) { return true }
        }
        if fw.hasPrefix(cf) {
            let cut = String(fw.dropFirst(cf.count))
            if foldedESSet.contains(cut) || foldedENSet.contains(cut) { return true }
        }
        return false
    }

    /// Every one-edit explanation of the token, best first,
    /// in log-rank space: -log rankEff(fix) - edit price.
    /// Word-deletion fixes sit this competition out (above);
    /// seeds and My Words one edit away also explain, pinned
    /// at rank 50 as the lab pins them. Mere completions
    /// never explain — the same filter autoFix applies.
    private func pairOneEditScores(_ fw: String) -> [(score: Double, surface: String)] {
        var out: [(score: Double, surface: String)] = []
        var seen = Set<String>()
        for kind in ["omission", "insertion", "substitution", "transposition"] {
            for cf in pairVariants(of: fw, kind: kind) {
                guard cf != fw, !cf.hasPrefix(fw), !seen.contains(cf) else { continue }
                seen.insert(cf)
                if pairIsWordDeletion(fw, cf) { continue }
                guard let surf = foldedSiblings[cf]?.first,
                      let cost = editCostOne(fw, cf) else { continue }
                out.append((score: -log(pairRankEff(cf)) - cost, surface: surf))
            }
        }
        for surf in seedWords + Array(personal) {
            let cf = fold(surf)
            guard cf != fw, !cf.hasPrefix(fw),
                  let cost = editCostOne(fw, cf) else { continue }
            out.append((score: -log(51.0) - cost, surface: surf))
        }
        return out.sorted { $0.score > $1.score }
    }

    /// The split evidence for one token: its best split into
    /// two dictionary words, and how clearly that split
    /// beats the best one-edit explanation of the token.
    private struct PairSplitInfo {
        var score: Double
        var first: String
        var second: String
        var runner: Double?
        var gap: Double
        var firstRank: Int?
        var secondRank: Int?
        var firstFold: String
        var secondFold: String
    }

    private func pairSplitInfo(_ fw: String) -> PairSplitInfo? {
        // A known word is never split, and his words neither.
        guard !foldedESSet.contains(fw), !foldedENSet.contains(fw),
              !pairGuarded(fw) else { return nil }
        let chars = Array(fw)
        guard chars.count >= 2 else { return nil }
        var cands: [(score: Double, first: String, second: String, fa: String, fb: String)] = []
        for i in 1..<chars.count {
            let a = String(chars[..<i]), b = String(chars[i...])
            guard let sa = foldedSiblings[a]?.first,
                  let sb = foldedSiblings[b]?.first else { continue }
            let s = -(log(pairRankEff(a)) + log(pairRankEff(b)))
            cands.append((score: s, first: sa, second: sb, fa: a, fb: b))
        }
        guard !cands.isEmpty else { return nil }
        let ranked = cands.sorted { $0.score > $1.score }
        let best = ranked[0]
        let fixes = pairOneEditScores(fw)
        let gap = fixes.first.map { best.score - $0.score } ?? Double.infinity
        return PairSplitInfo(score: best.score, first: best.first, second: best.second,
                             runner: ranked.count > 1 ? ranked[1].score : nil,
                             gap: gap,
                             firstRank: pairRank[best.fa], secondRank: pairRank[best.fb],
                             firstFold: best.fa, secondFold: best.fb)
    }

    /// How often the two halves of a split follow each
    /// other as a sequence: the lab's seed tables
    /// (BigramData, top 5.000 pairs per language —
    /// Spanish since v0.48i, English since v0.55i, plus
    /// the twin-domain seed since v0.57i; a pair attested
    /// in several takes the MAX) plus HIS
    /// OWN learned counts from the noteCompleted store
    /// — the hybrid entry #13 measured as neutral on
    /// the bench and free insurance off it. Absent
    /// pair = 0.
    private func bigramPairCount(_ fa: String, _ fb: String) -> Int {
        BigramData.seedCount(fa, fb) + learnedBigramCount(fa, fb)
    }

    /// The learned half of the pair count, read out of
    /// the noteCompleted store (bk_bigrams_v1: previous
    /// word -> follower -> count). Its keys are SURFACES
    /// (the previous word lowercased, the follower as it
    /// was completed), so the folded pair is matched
    /// surface by surface: every surface of the first
    /// half as a key, every follower that folds to the
    /// second half counted.
    private func learnedBigramCount(_ fa: String, _ fb: String) -> Int {
        var prevs = Set<String>([fa])
        if let sibs = foldedSiblings[fa] {
            for s in sibs { prevs.insert(s.lowercased()) }
        }
        var total = 0
        for p in prevs {
            guard let followers = bigrams[p] else { continue }
            for (next, c) in followers where fold(next) == fb { total += c }
        }
        return total
    }

    /// The split verdict at the lab's operating point: the
    /// score — with the function-word prior, +1.5 when both
    /// halves are everyday words (rank <= 3000; it is what
    /// separates "o por" from "vigila no") — clears -10.0,
    /// no rival split crowds it, and it beats the best
    /// competing one-edit fix by 1.5.
    /// v0.48i (Corrector Lab Phase 3, LABLOG entry #12):
    /// the bigram context term joins the same channel —
    /// the boost 0.5 * log10(2C+1), C the pair count of
    /// the two halves as a sequence (seed + learned, see
    /// bigramPairCount), lifts the score AND the
    /// competition gap, exactly where experiments12's
    /// split_fires_ctx adds it. C = 0 -> boost 0 -> the
    /// v0.45i verdict, untouched. The prior is kept, as
    /// adopted: the two stack, and their failure modes
    /// are independent.
    private func pairSplitFires(_ info: PairSplitInfo) -> Bool {
        var bonus = 0.0
        if let ra = info.firstRank, let rb = info.secondRank, ra <= 3000, rb <= 3000 {
            bonus = 1.5
        }
        let ctxBoost = 0.5 * log10(2.0 * Double(bigramPairCount(info.firstFold, info.secondFold)) + 1.0)
        let s = info.score + bonus + ctxBoost
        guard s >= -10.0 else { return false }
        if let r = info.runner, s - r < 0.0 { return false }
        return info.gap + bonus + ctxBoost >= 1.5
    }

    /// prev+word read as one word: its dictionary surface
    /// and the log-rank evidence for the merge, or nil when
    /// the concatenation is no dictionary word — or when
    /// either side is his (Principle #1).
    private func pairJoinCandidate(_ prev: String, _ w: String) -> (surface: String, score: Double)? {
        let fp = fold(prev), ft = fold(w)
        guard !pairGuarded(fp), !pairGuarded(ft) else { return nil }
        let joined = fp + ft
        guard let surf = foldedSiblings[joined]?.first else { return nil }
        let score = log(pairRankEff(fp)) + log(pairRankEff(ft)) - log(pairRankEff(joined))
        return (surface: surf, score: score)
    }

    /// One-edit neighbours of prev+word, best first, priced
    /// like the exact join minus the edit's price. The pool
    /// follows the Phase 1 rule: dropped-letter candidates
    /// search the whole dictionary, every other edit shape
    /// only the top 6000 (by rank, as the lab's index does).
    private func pairFuzzyCandidates(_ prev: String, _ w: String) -> [(score: Double, surface: String)] {
        let fp = fold(prev), ft = fold(w)
        guard !pairGuarded(fp), !pairGuarded(ft) else { return [] }
        let concat = fp + ft
        let base = log(pairRankEff(fp)) + log(pairRankEff(ft))
        var best: [String: (score: Double, surface: String)] = [:]
        func consider(_ cf: String, topOnly: Bool) {
            guard cf != concat, !cf.hasPrefix(concat) else { return }
            if topOnly { guard let r = pairRank[cf], r < 6000 else { return } }
            guard let surf = foldedSiblings[cf]?.first,
                  let cost = editCostOne(concat, cf) else { return }
            let s = base - log(pairRankEff(cf)) - cost
            if best[cf] == nil || s > best[cf]!.score { best[cf] = (score: s, surface: surf) }
        }
        for cf in pairVariants(of: concat, kind: "omission") { consider(cf, topOnly: false) }
        for kind in ["insertion", "substitution", "transposition"] {
            for cf in pairVariants(of: concat, kind: kind) { consider(cf, topOnly: true) }
        }
        return best.values.sorted { $0.score > $1.score }
    }

    /// The fuzzy join's verdict: its winner clears 6.0 and
    /// beats the runner-up candidate by 1.5 (a lone candidate
    /// needs no margin — there is no rival reading).
    private func pairFuzzyFires(_ fuzzy: [(score: Double, surface: String)]) -> Bool {
        guard let f0 = fuzzy.first, f0.score >= 6.0 else { return false }
        return fuzzy.count == 1 || f0.score - fuzzy[1].score >= 1.5
    }

    /// What a pair fix did, in the shape the completion path
    /// and the undo chip need: the original text (restored
    /// verbatim by an undo), the text that now stands, the
    /// words to feed the bigram counts (a split only), and
    /// the folded forms an undo blacklists forever.
    private struct PairFix {
        var originalText: String
        var finalText: String
        var feedWords: [String]?
        var blacklist: [String]
    }

    /// Judge the pair (previous word, just-completed word)
    /// and, when a pair rule fires, rewrite the document on
    /// the spot. Returns the fix for the undo chip, or nil —
    /// and then the single-word flow runs exactly as before.
    private func pairFix(for w: String) -> PairFix? {
        let fw = fold(w)
        // Hard guards, before any pair logic: his
        // never-correct list, all-caps words (acronyms and
        // intentions, as in autoFix), and Principle #1.
        guard !noCorrect.contains(fw), !pairGuarded(fw) else { return nil }
        if w.count >= 2 && w == w.uppercased() { return nil }
        let prev = previousWord(before: w)
        if let p = prev, noCorrect.contains(fold(p)) { return nil }

        let info = pairSplitInfo(fw)
        var joinCand: (surface: String, score: Double)? = nil
        var fuzzy: [(score: Double, surface: String)] = []
        var suppressed = false
        if let p = prev, !(p.count >= 2 && p == p.uppercased()) {
            joinCand = pairJoinCandidate(p, w)
            fuzzy = pairFuzzyCandidates(p, w)
            // Arbitration (the lab's iteration 3 lesson): a
            // split must beat EVERY reading of the same
            // keystrokes — when the pair reads as one word,
            // exactly or one edit away, the split is silent
            // and the join stages decide.
            if let jc = joinCand, jc.score >= 8.0 { suppressed = true }
            else if pairFuzzyFires(fuzzy) { suppressed = true }
        }
        if !suppressed, let info = info, pairSplitFires(info),
           !pairSplitBlockedByLang(info, before: w, prev: prev) {
            var first = info.first
            if let f = w.first, f.isUppercase {
                first = first.prefix(1).uppercased() + first.dropFirst()
            }
            let replacement = first + " " + info.second
            for _ in w { textDocumentProxy.deleteBackward() }
            textDocumentProxy.insertText(replacement)
            localWord = replacement
            return PairFix(originalText: w, finalText: replacement,
                           feedWords: [first, info.second], blacklist: [fw])
        }
        if let p = prev, let jc = joinCand, jc.score >= 8.0 {
            return applyPairJoin(prev: p, typed: w, joined: jc.surface)
        }
        if let p = prev, pairFuzzyFires(fuzzy), let f0 = fuzzy.first {
            return applyPairJoin(prev: p, typed: w, joined: f0.surface)
        }
        return nil
    }

    /// Rewrite "prev word" as the single joined word and
    /// shape the undo payload: his original two words back,
    /// both folded forms blacklisted by an undo.
    private func applyPairJoin(prev: String, typed w: String, joined: String) -> PairFix {
        var out = joined
        if let f = prev.first, f.isUppercase {
            out = out.prefix(1).uppercased() + out.dropFirst()
        }
        for _ in 0..<(w.count + 1 + prev.count) { textDocumentProxy.deleteBackward() }
        textDocumentProxy.insertText(out)
        localWord = out
        return PairFix(originalText: prev + " " + w, finalText: out,
                       feedWords: nil, blacklist: [fold(prev), fold(w)])
    }

    // MARK: - v0.9: space-bar trackpad (Brian)

    /// Long-press on space = trackpad: hold the bar and drag sideways
    /// to walk the cursor letter by letter through text already
    /// written — the iPhone gesture he loves. This REPLACES the
    /// prudent corrector's switch, which moved to the app's Opciones
    /// page (his call: the long-press is ONLY the cursor now).
    private var trackpadLastX: CGFloat = 0
    private var trackpadRemainder: CGFloat = 0

    @objc private func spaceLongPressed(_ gesture: UILongPressGestureRecognizer) {
        guard let bar = gesture.view else { return }
        switch gesture.state {
        case .began:
            KeyButton.trackpadMode = true
            trackpadLastX = gesture.location(in: bar).x
            trackpadRemainder = 0
            // The bar commits its space on touch-down, before this
            // gesture is even recognised. If THIS touch just typed that
            // trailing space, take it back so the walk starts where
            // his text actually ended. A ". " from a double-space is a
            // sentence end — never half-eaten.
            if let last = lastSpaceAt, Date().timeIntervalSince(last) < 1.2 {
                let ctx = textDocumentProxy.documentContextBeforeInput ?? ""
                if ctx.hasSuffix(" "), !ctx.hasSuffix(". ") {
                    textDocumentProxy.deleteBackward()
                    lastSpaceAt = nil
                    localWord = currentWord()
                }
            }
            flashBar("Cursor ↔", "drag")
        case .changed:
            let x = gesture.location(in: bar).x
            trackpadRemainder += x - trackpadLastX
            trackpadLastX = x
            let step: CGFloat = 9   // points of drag per letter walked
            while trackpadRemainder >= step {
                textDocumentProxy.adjustTextPosition(byCharacterOffset: 1)
                trackpadRemainder -= step
            }
            while trackpadRemainder <= -step {
                textDocumentProxy.adjustTextPosition(byCharacterOffset: -1)
                trackpadRemainder += step
            }
        case .ended, .cancelled, .failed:
            KeyButton.trackpadMode = false
            updateSuggestions()
        default:
            break
        }
    }

    @objc private func refreshBar() { updateSuggestions() }

    /// v0.12: true when two folded words are exactly one edit apart
    /// (insertion, deletion, substitution or transposition).
    /// v0.27i: the AOSP price list for ONE edit, in pool points.
    /// v0.44i (Corrector Lab Phase 1): substitution is priced by
    /// physical key distance (2.0 x grid distance, cap 6.5) and
    /// a dropped letter costs 2.6. Then transposition, insertion.
    /// nil = not one edit.
    private func editCostOne(_ a: String, _ b: String) -> Double? {
        let x = Array(a), y = Array(b)
        if abs(x.count - y.count) > 1 { return nil }
        if x.count == y.count {
            var diffs: [Int] = []
            for i in x.indices where x[i] != y[i] { diffs.append(i) }
            if diffs.count == 1 {
                let i = diffs[0]
                // v0.44i (Corrector Lab Phase 1): SPATIAL price —
                // 2.0 x the Euclidean distance between the two
                // keys on the real rows, capped at 6.5. An
                // orthogonal neighbour costs 2.0 (as before), a
                // diagonal ~2.8, a far key up to 6.5: far-key
                // rivals stop stealing dropped-letter fixes. A
                // letter with no key position keeps the old 3.8.
                if let p = keyPositions[x[i]], let q = keyPositions[y[i]] {
                    let dc = Double(p.col - q.col), dr = Double(p.row - q.row)
                    return min(6.5, 2.0 * (dc * dc + dr * dr).squareRoot())
                }
                return 3.8
            }
            if diffs.count == 2 {
                let i = diffs[0], j = diffs[1]
                if j == i + 1 && x[i] == y[j] && x[j] == y[i] { return 5.6 }
            }
            return nil
        }
        let (short, long) = x.count < y.count ? (x, y) : (y, x)
        var i = 0, j = 0, skipped = false
        while i < short.count {
            if short[i] == long[j] {
                i += 1; j += 1
            } else {
                if skipped { return nil }
                skipped = true
                j += 1
            }
        }
        // v0.44i (Corrector Lab Phase 1): a dropped letter
        // (the candidate is longer) now costs 2.6, not 4.7 —
        // it is Brian's most common error and the old price
        // was strangling its fixes. An extra letter (he typed
        // longer) stays 7.2.
        return x.count < y.count ? 2.6 : 7.2   // a is the typed text
    }

    /// v0.26 (AOSP audit): physical key neighbours, from the actual
    /// rows — a graze substitution (i for o) should outrank a far-key
    /// substitution of a slightly more frequent word.
    private let keyNeighbours: [Character: Set<Character>] = {
        let rows = ["qwertyuiop", "asdfghjklñ", "zxcvbnm"].map { Array($0) }
        var map: [Character: Set<Character>] = [:]
        for (r, row) in rows.enumerated() {
            for (i, ch) in row.enumerated() {
                var set: Set<Character> = []
                for dr in -1...1 {
                    let rr = r + dr
                    guard rr >= 0, rr < rows.count else { continue }
                    for di in -1...1 where !(dr == 0 && di == 0) {
                        let ii = i + di
                        if ii >= 0, ii < rows[rr].count { set.insert(rows[rr][ii]) }
                    }
                }
                map[ch] = set
            }
        }
        return map
    }()

    /// v0.44i (Corrector Lab Phase 1): each key's (column, row)
    /// on the same real rows keyNeighbours is built from — the
    /// ruler for the spatial substitution price in editCostOne.
    private let keyPositions: [Character: (col: Int, row: Int)] = {
        let rows = ["qwertyuiop", "asdfghjklñ", "zxcvbnm"]
        var map: [Character: (col: Int, row: Int)] = [:]
        for (r, row) in rows.enumerated() {
            for (i, ch) in Array(row).enumerated() { map[ch] = (i, r) }
        }
        return map
    }()

    private func computeSuggestions(for prefix: String) -> [String] {
        if prefix.isEmpty {
            // No word in progress: v0.6 — first, what HIS phrases say
            // comes next (bigrams); then his most-used learned words.
            var out: [String] = []
            if let prev = lastCompletedWord?.lowercased(),
               let followers = bigrams[prev] {
                out += followers.sorted { $0.value > $1.value }.prefix(3).map { $0.key }
            }
            if out.count < 8 {
                for w in learned.sorted { $0.value > $1.value } where !out.contains(w.key) {
                    out.append(w.key)
                    if out.count == 8 { break }
                }
            }
            return out
        }
        let fp = fold(prefix)
        // v0.27i (Brian — "no con calma", 2026-11-19): the UNIFIED
        // SCORER, AOSP style. Every candidate goes into ONE pool and
        // is priced the same way: frequency, minus the cost of the
        // evidence against it (letters still to complete; one edit
        // from editCostOne's price list), plus a bonus when the word
        // follows his previous word in his own phrases. Pass ORDER
        // no longer decides the chips — a frequent word one graze
        // away can finally beat a rare exact-prefix word.
        var pool: [String: (word: String, score: Double, seq: Int)] = [:]
        var poolSeq = 0
        func accented(_ s: String) -> Bool {
            s.folding(options: .diacriticInsensitive, locale: nil) != s
        }
        func addToPool(_ surface: String, _ score: Double) {
            let f = fold(surface)
            if let cur = pool[f] {
                if score > cur.score + 0.01 {
                    pool[f] = (surface, score, cur.seq)
                } else if score > cur.score - 0.01,
                          !accented(cur.word), accented(surface) {
                    // v0.9's rule survives: the accented twin wins.
                    pool[f] = (surface, max(score, cur.score), cur.seq)
                }
                return
            }
            pool[f] = (surface, score, poolSeq)
            poolSeq += 1
        }
        func freqScore(_ rank: Int, _ total: Int) -> Double {
            40.0 * (1.0 - Double(rank) / Double(max(1, total)))
        }
        let prevFollowers = lastCompletedWord.flatMap { bigrams[$0.lowercased()] }
        func contextBonus(_ surface: String) -> Double {
            guard let fol = prevFollowers,
                  let c = fol[surface] ?? fol[surface.lowercased()] else { return 0 }
            return min(15.0, Double(c) * 3.0)
        }
        for (i, seed) in seedWords.enumerated() where foldedSeeds[i].hasPrefix(fp) {
            addToPool(seed, 95 + contextBonus(seed))
        }
        // v0.6: his pinned personal words outrank merely-learned ones.
        for w in personal.sorted { (learned[$0] ?? 0) > (learned[$1] ?? 0) }
        where fold(w).hasPrefix(fp) {
            addToPool(w, 90 + contextBonus(w))
        }
        let learnedMatches = learned
            .filter { (learnedFolded[$0.key] ?? fold($0.key)).hasPrefix(fp) }
            .sorted { $0.value > $1.value }
        for m in learnedMatches {
            addToPool(m.key, 55 + min(25.0, Double(m.value) * 2.0) + contextBonus(m.key))
        }
        // Completions, priced per letter still missing (AOSP: the
        // first completed letter is the expensive one). An EXACT
        // folded match — he typed the word itself — gets promoted.
        let dictWords = lang == "en" ? WordLists.en : WordLists.es
        let dictFolded = lang == "en" ? foldedEN : foldedES
        func addCompletions(_ words: [String], _ folded: [String]) {
            var added = 0
            for (i, w) in words.enumerated() where folded[i].hasPrefix(fp) {
                let extra = folded[i].count - fp.count
                var s = freqScore(i, words.count) + contextBonus(w)
                if extra == 0 { s += 12 }
                else { s -= 4.8 + 0.1 * Double(extra - 1) }
                addToPool(w, s)
                added += 1
                if added >= 80 { break }
            }
        }
        addCompletions(dictWords, dictFolded)
        if lang == "bi" { addCompletions(WordLists.en, foldedEN) }
        // v0.19's tilde twin, now priced into the pool (plain first).
        // v0.70i (Corrector Lab Phase 9, LABLOG entry #39):
        // the twinClass path joins this site, and in a
        // determiner frame the twin outranks the plain
        // chip. Brian's S75 "mamas" committed plain by
        // chip because the bar priced the pair plain-first
        // (62 vs 61.5) even after "las" — the frame where
        // pattern 4 would have fired mamás on a space
        // completion, but a chip commit bypasses the judge.
        // When the typed word is a twinClass fold (the
        // plain form complete, mamas/version/cafe) the
        // pair prices here regardless of the final letter
        // (the vowel path below never saw s-final twins);
        // when the last context token is one of pattern
        // 4's 26 determiners, the twin prices at 63.0 —
        // above the plain 62 — so the first chip IS the
        // Spanish word. Bench: det-frame chip0 right 496
        // (today 0), English frames unchanged.
        // v0.72i (LABLOG entry #44): the synthesised
        // twin, captured for the out loop — when the
        // plain surface wins a chip for an UNKNOWN
        // typed word, its synthesised twin must ride
        // right behind it (the pool's fold key
        // otherwise swallows the pair: "autocorreccion"
        // showed no "autocorrección" chip to tap).
        var synthTwin: String? = nil
        if lang != "en" {
            let lower = prefix.lowercased()
            var twin: String? = nil
            var classTwin = false
            if lower == fp, let ct = BigramData.twinClass[fp] {
                twin = ct
                classTwin = true
            } else if lower == fp, let pt = BigramData.paradigmTwin[fp] {
                // v0.81i (LABLOG entry #57): the
                // paradigm-twin table — 2,735 folds
                // (fallo/fallo\u0301 class) whose preterite
                // twin no list attests, so the synth
                // path below never reached them
                // (longerExists: fallos). The table
                // entry is the known-word exemption:
                // the twin rides as a chip at 61.5,
                // under the plain form — chips never
                // auto-fire, the human is the margin.
                twin = pt
            } else if prefix.count >= 4,
                      let last = lower.last, "aeiou".contains(last) {
                let longerExists = dictFolded.contains {
                    $0.count > fp.count && $0.hasPrefix(fp)
                }
                if !longerExists {
                    let accents: [Character: Character] = ["a": "á", "e": "é", "i": "í", "o": "ó", "u": "ú"]
                    if lower.hasSuffix("ia") {
                        twin = String(lower.dropLast(2)) + "ía"
                    } else if lower.hasSuffix("io") {
                        twin = String(lower.dropLast(2)) + "ío"
                    } else if let a = accents[last] {
                        twin = String(lower.dropLast()) + String(a)
                    }
                }
            }
            if let twin, twin != lower {
                if !classTwin { synthTwin = twin }
                addToPool(lower, 62 + contextBonus(lower))
                let detGate = classTwin
                    && (contextFoldedTokens(before: prefix).last
                        .map { BigramData.twinDeterminers.contains($0) } ?? false)
                addToPool(twin, (detGate ? 63.0 : 61.5) + contextBonus(twin))
            }
        }
        // v0.19: iOS's own spell checker, priced in like everyone else.
        if prefix.count >= 3 {
            if checkerCacheWord != prefix {
                checkerCacheWord = prefix
                let ns = prefix as NSString
                checkerCache = textChecker.guesses(
                    forWordRange: NSRange(location: 0, length: ns.length),
                    in: prefix,
                    language: lang == "en" ? "en" : "es") ?? []
            }
            for g in checkerCache where g != prefix {
                addToPool(g, 34 + contextBonus(g))
            }
        }
        // Near-words (v0.12), priced by editCostOne instead of order.
        if prefix.count >= 3 {
            // v0.60i (lab entry #26, variant B — the avanzada
            // case): when the typed word is KNOWN — its fold
            // lives in either dictionary, the seeds or My Words
            // (isKnownWord) — the two dictionary near-word scans
            // below are skipped whole. Every entry they can add
            // is by construction exactly one edit from the typed
            // fold: a sibling chip parked beside a word that is
            // already right, one thumb-graze from replacing it
            // with no autoFix and no undo chip. The census put
            // that exposure at 83.9% of ES tokens (72.5% EN);
            // the rule removes the dict-near share of it
            // entirely. NOT filtered, by the same entry:
            // completions, the tilde twin, checker guesses,
            // learned words, the emoji slot, the quoted chip —
            // and the seed/personal near channel below (his
            // words stay king). For UNKNOWN typed words the bar
            // behaves exactly as before: their corrections live
            // in this channel.
            let typedKnown = isKnownWord(prefix)
            if !typedKnown {
                for (i, w) in dictWords.enumerated().prefix(4000)
                where !dictFolded[i].hasPrefix(fp) {
                    if let cost = editCostOne(fp, dictFolded[i]) {
                        addToPool(w, freqScore(i, dictWords.count) - cost + contextBonus(w))
                    }
                }
                if lang == "bi" {
                    for (i, w) in WordLists.en.enumerated().prefix(4000)
                    where !foldedEN[i].hasPrefix(fp) {
                        if let cost = editCostOne(fp, foldedEN[i]) {
                            addToPool(w, freqScore(i, WordLists.en.count) - cost + contextBonus(w))
                        }
                    }
                }
            }
            // v0.46i (Brian — the Gorita case, lab entry #10):
            // seeds and My Words ALSO enter through this
            // near-word channel, at their base minus the edit
            // price. Until now they were prefix-only in the
            // bar, so one wrong letter inside a saved word
            // (gorota for Gorita) removed it from every
            // channel at once and he had to delete back to
            // "gor"/"gori" before she was offered again.
            for (i, seed) in seedWords.enumerated()
            where !foldedSeeds[i].hasPrefix(fp) {
                if let cost = editCostOne(fp, foldedSeeds[i]) {
                    addToPool(seed, 95 - cost)
                }
            }
            for w in personal.sorted { (learned[$0] ?? 0) > (learned[$1] ?? 0) }
            where !fold(w).hasPrefix(fp) {
                if let cost = editCostOne(fp, fold(w)) {
                    addToPool(w, 90 - cost)
                }
            }
        }
        // v0.21: the word -> emoji offer lives in emojiSlot(), last chip.
        let ranked = pool.values
            .sorted { $0.score != $1.score ? $0.score > $1.score : $0.seq < $1.seq }
        // v0.34i (Brian): a winner whose folded twin carries a
        // tilde in the dictionary shows BOTH surfaces — "esta" and
        // "está" — instead of the pool's folded key swallowing
        // one of them; with 8 chips there is room for the pair.
        var out: [String] = []
        for e in ranked {
            out.append(e.word)
            // v0.72i (LABLOG entry #44): the plain
            // surface of an unknown typed word carries
            // its synthesised twin immediately behind
            // it — the pair the fold key swallowed.
            if e.word == prefix.lowercased(), !isKnownWord(prefix),
               let st = synthTwin, !out.contains(st) {
                out.append(st)
            }
            if let sib = accentSibling(of: e.word), !out.contains(sib) {
                out.append(sib)
            }
            // v0.36i (Brian): English contractions are the same
            // story as the tildes — the frequency lists are
            // letters-only, so "don't" can never be a pool word.
            // Its plain twin is: offer the pair (dont / don't,
            // im / I'm, cant / can't...) whenever English is on.
            if lang != "es", let twin = contractionTwin(of: e.word), !out.contains(twin) {
                out.append(twin)
            }
            if out.count >= 8 { break }
        }
        // v0.72i (LABLOG entry #43): contraction-first
        // — when pattern 7's A/L decision already
        // knows the contraction, the bar leads with
        // it, so the chip and the space agree.
        if let s = pattern7BarSurface(typed: prefix) {
            if let idx = out.firstIndex(of: s) { out.remove(at: idx) }
            out.insert(s, at: 0)
            out = Array(out.prefix(8))
        }
        // v0.47i (pair memory): the boost is the LAST step
        // — the memorised target is pinned to the front of
        // this list before updateSuggestions prepends
        // anything of its own (design §3.1).
        return pairMemoryBoost(Array(out.prefix(8)), typedFold: fp)
    }

    /// v0.34i: folded form -> its dictionary surfaces, for words
    /// that live in two surfaces (esta/está, que/qué, si/sí...).
    private lazy var foldedSiblings: [String: [String]] = {
        var m: [String: [String]] = [:]
        for w in WordLists.es + WordLists.en {
            let f = fold(w)
            if m[f] == nil { m[f] = [w] }
            else if !m[f]!.contains(w) { m[f]!.append(w) }
        }
        return m
    }()
    private func accentSibling(of word: String) -> String? {
        guard let group = foldedSiblings[fold(word)], group.count > 1 else { return nil }
        return group.first { $0 != word }
    }

    /// v0.36i: letters-only form -> contraction surface. The
    /// standard English contractions; the plain form is what the
    /// dictionary holds, the apostrophe form is what he wants
    /// to be able to tap.
    private static let contractions: [String: String] = [
        "dont": "don't", "cant": "can't", "wont": "won't",
        "isnt": "isn't", "arent": "aren't", "didnt": "didn't",
        "doesnt": "doesn't", "couldnt": "couldn't",
        "wouldnt": "wouldn't", "shouldnt": "shouldn't",
        "havent": "haven't", "hasnt": "hasn't", "hadnt": "hadn't",
        "wasnt": "wasn't", "werent": "weren't", "aint": "ain't",
        "mustnt": "mustn't", "neednt": "needn't",
        "im": "I'm", "ive": "I've", "ill": "I'll", "id": "I'd",
        "youre": "you're", "youve": "you've", "youll": "you'll",
        "youd": "you'd",
        "hes": "he's", "hell": "he'll",
        "shes": "she's", "shell": "she'll",
        "its": "it's", "itll": "it'll",
        "weve": "we've", "were": "we're", "wed": "we'd",
        "theyre": "they're", "theyve": "they've",
        "theyll": "they'll", "theyd": "they'd",
        "lets": "let's", "thats": "that's", "whats": "what's",
        "wheres": "where's", "heres": "here's", "theres": "there's",
        "whos": "who's", "hows": "how's", "whens": "when's",
        // v0.72i (LABLOG entry #43): the map's gaps —
        // pattern 7's A-table fires these at the
        // space; the bar offers them too.
        "hed": "he'd", "itd": "it'd", "whys": "why's",
        "thatd": "that'd", "whatd": "what'd",
        "couldve": "could've", "wouldve": "would've",
        "shouldve": "should've", "mightve": "might've",
        "mustve": "must've", "oclock": "o'clock",
        "maam": "ma'am", "yall": "y'all",
    ]
    private func contractionTwin(of word: String) -> String? {
        Self.contractions[fold(word)]
    }

    /// v0.37i (Brian): the word on the chip is the very word he
    /// typed, and NEITHER dictionary knows it — a name, a place,
    /// his own word (his case: "Chichibu", typed at work, tapped
    /// on its lone chip, and NOT saved). Tapping that chip saves
    /// it to My Words, the way tapping the quoted word on other
    /// keyboards adds it to the user dictionary.
    private func isSaveable(_ word: String, typed: String) -> Bool {
        let f = fold(word)
        // v0.72i (LABLOG entry #44): the saveable
        // test is diacritic-SENSITIVE — the chip
        // must be the very word he typed, tilde and
        // all. The fold test quoted the accented
        // twin as saveable ("autocorrección" wore
        // the quotes while the plain word he typed
        // went unquoted and unsaveable).
        guard f.count >= 2, word.lowercased() == typed.lowercased() else { return false }
        // v0.40i (Brian): a word already in My Words is NOT
        // saveable — the quotes mean "tap to save me", and
        // showing them for a word he already saved (his rumir,
        // saved and still quoted) makes it look unsaved.
        if personal.contains(where: { fold($0) == f }) { return false }
        return !foldedESSet.contains(f) && !foldedENSet.contains(f)
    }

    /// v0.21 (Brian): the SIXTH chip (bottom-right) belongs to
    /// emojis alone — the word->emoji match for what he is typing
    /// (two-word pair first, then the single word; the bilingual
    /// map, consulted in both languages as always), or, when
    /// nothing matches, his most-used emoji.
    private func emojiSlot() -> String { emojiOffer().emoji }

    /// v0.41i (Brian): the emoji offer plus how many characters
    /// it REPLACES. When the emoji comes from his word — the
    /// curated pair, a two-word pair, or the official names —
    /// tapping it swaps the word for the emoji: he typed
    /// "smile", tapped the face and got "Smile😀", word AND
    /// emoji side by side, which makes no sense (his words).
    /// The fallback emoji (his most-used) is not tied to any
    /// word, so it replaces nothing and just inserts, as
    /// before. Mid-word (a suffix after the cursor) never
    /// replaces either — the match is only the typed prefix.
    private func emojiOffer() -> (emoji: String, replace: Int) {
        let prefix = localWord
        if !prefix.isEmpty, wordSuffix().isEmpty {
            let fp = fold(prefix)
            if let ctx = textDocumentProxy.documentContextBeforeInput,
               ctx.count > prefix.count {
                let before = String(ctx.dropLast(prefix.count))
                if let prev = before.split(separator: " ").last,
                   let hit = EmojiData.wordEmoji[fold(String(prev)) + " " + fp] {
                    // The pair suggested it: both words go.
                    let tail = String(prev) + " " + prefix
                    if ctx.hasSuffix(tail) { return (hit, tail.count) }
                    return (hit, prefix.count)
                }
            }
            if let hit = EmojiData.wordEmoji[fp] { return (hit, prefix.count) }
            // v0.34i: the official CLDR names, English + Spanish.
            if let hit = EmojiData.nameEmoji[fp] { return (hit, prefix.count) }
        }
        return (topEmojis().first ?? "😀", 0)
    }

    // MARK: - v0.35i emoji search (Brian): a 🔍 on the emoji page
    // opens a search over the official names. The letters page
    // stays up, but keys feed the query; the bar shows the query
    // on chip 1, up to 7 result emojis, and ✕. A tap on a result
    // inserts it into the document and closes the search.
    private var emojiSearchOn = false
    private var emojiQuery = ""
    private var emojiResults: [String] = []

    /// emoji -> the folded words that summon it (the name index
    /// and his curated pairs, inverted), in emoji-page order.
    private lazy var emojiWords: [(emoji: String, words: [String])] = {
        var m: [String: [String]] = [:]
        for (w, e) in EmojiData.nameEmoji { m[e, default: []].append(w) }
        for (w, e) in EmojiData.wordEmoji where !(m[e]?.contains(w) ?? false) {
            m[e, default: []].append(w)
        }
        return EmojiData.all.compactMap { e in m[e].map { (emoji: e, words: $0) } }
    }()

    private func computeEmojiResults() -> [String] {
        let qw = emojiQuery.components(separatedBy: CharacterSet.letters.inverted)
            .map { fold($0) }.filter { !$0.isEmpty }
        guard !qw.isEmpty else { return Array(topEmojis().prefix(7)) }
        var exact: [String] = []
        var prefixOnly: [String] = []
        for item in emojiWords {
            var ok = true
            var allExact = true
            for q in qw {
                if item.words.contains(q) { continue }
                if item.words.contains(where: { $0.hasPrefix(q) }) { allExact = false; continue }
                ok = false; break
            }
            if ok {
                if allExact { exact.append(item.emoji) } else { prefixOnly.append(item.emoji) }
            }
        }
        return Array((exact + prefixOnly).prefix(7))
    }

    private func renderEmojiSearch() {
        emojiResults = computeEmojiResults()
        chips[0].setTitle(emojiQuery.isEmpty ? "🔍 busca un emote…" : "🔍 " + emojiQuery, for: .normal)
        chips[0].isEnabled = true
        chips[0].alpha = 1
        for i in 1...7 {
            let chip = chips[i]
            if i - 1 < emojiResults.count {
                chip.setTitle(emojiResults[i - 1], for: .normal)
                chip.titleLabel?.font = .systemFont(ofSize: 20)
                chip.isEnabled = true
                chip.alpha = 1
            } else {
                chip.setTitle("", for: .normal)
                chip.isEnabled = false
                chip.alpha = 0.35
            }
        }
        chips[8].setTitle("✕", for: .normal)
        chips[8].isEnabled = true
        chips[8].alpha = 1
    }

    @objc private func emojiSearchTapped() {
        emojiSearchOn = true
        emojiQuery = ""
        showLetters()
        updateSuggestions()
    }

    private func exitEmojiSearch() {
        emojiSearchOn = false
        emojiQuery = ""
        for chip in chips {
            chip.titleLabel?.font = .systemFont(ofSize: chipFont, weight: .medium)
        }
        updateSuggestions()
    }

    /// v0.9 (Brian): a chip shows the word AS IT WILL BE INSERTED —
    /// capitalised at a sentence start (Shift on), plain mid-sentence.
    private func displayForm(_ w: String) -> String {
        guard shift != .off, let f = w.first else { return w }
        return f.uppercased() + w.dropFirst()
    }

    private func updateSuggestions() {
        // v0.35i: while the emoji search is open, the bar is the
        // search UI — query, results, ✕.
        if emojiSearchOn { renderEmojiSearch(); return }
        guard suggestionBar != nil else { return }
        guard suggEnabled else {
            currentSuggestions = []
            tapWord = nil   // v0.51i: no bar, no tap-word state
            for chip in chips {
                chip.setTitle("", for: .normal)
                chip.isEnabled = false
                chip.alpha = 0.35
            }
            return
        }
        // v0.31i (Brian's screenshot, 2026-11-24): the mirror
        // localWord is kept by blind append/removeLast and can
        // desync from the document when he goes back into a
        // word (his chips were computed for "q" while the field
        // clearly held "porq"). From now on the DOCUMENT is the
        // truth at compute time, whatever path led here; a SUGG
        // log line marks every resync so his touch log shows
        // exactly what the keyboard saw.
        let proxyWord = currentWord()
        if proxyWord != localWord {
            if logEnabled { logEvent(k: "SUGG", m: "resync \(localWord)->\(proxyWord) suf=\(wordSuffix())", viewPoint: .zero, frame: nil) }
            localWord = proxyWord
        }
        // v0.30i (Brian): cursor INSIDE a word (he went back to
        // fix it) — judge the WHOLE word, letters after the
        // cursor included, not just the fresh prefix he is
        // retyping. And every offer wears the typed case.
        editSuffix = wordSuffix()
        if let tw = tapWordCandidate() {
            // v0.51i (Corrector Lab Phase 5): TAP-WORD
            // mode — this refresh came from a cursor move
            // onto a finished word, so the bar holds that
            // word's ALTERNATIVES (tapAlternatives), not
            // the typing pool. The surfaces are final as
            // computed: no typedCaseForm re-case, and no
            // undo or verbatim prepends — the undo offer
            // and this mode are mutually exclusive by
            // construction, and seat 0 IS the word itself.
            tapWord = tw.word
            tapFromSelection = tw.fromSelection
            currentSuggestions = tapAlternatives(for: tw.word)
        } else {
            tapWord = nil
            tapFromSelection = false
            let target = editSuffix.isEmpty ? localWord : localWord + editSuffix
            currentSuggestions = computeSuggestions(for: target).map { typedCaseForm($0) }
            if let u = undoOffer {
                currentSuggestions = Array(([u.original] + currentSuggestions).prefix(8))
            }
            // v0.72i (LABLOG entry #45): the mark undo
            // offer takes the first seat the same way
            // — the quoted opening mark, one tap to
            // take it back out.
            if markUndoVisible(), let mu = pendingMarkUndo {
                // v0.76i: a tilde-only offer seats the
                // original word, like the word undo.
                let seat = mu.mark != "" ? mu.mark : (mu.tildes.first?.original ?? mu.split?.original ?? mu.mark)
                currentSuggestions = Array(([seat] + currentSuggestions).prefix(8))
            }
            // v0.38i (Brian): his own word ALWAYS has the first
            // seat. "rumir" got eight near-words and no quoted
            // chip to save it with, because the verbatim word
            // only reached the bar when some source happened to
            // offer it (Ogawamachi was luck). Now an unknown
            // typed word leads the bar — in quotes, via the
            // saveable rendering — and tapping it saves it.
            // v0.72i (LABLOG entry #44): the verbatim
            // test is diacritic-sensitive too — an
            // accented twin on the bar is not his
            // word's seat; his plain word still leads.
            if target.count >= 2, !isKnownWord(target),
               !currentSuggestions.contains(where: { $0.lowercased() == target.lowercased() }) {
                currentSuggestions = Array(([target] + currentSuggestions).prefix(8))
            }
        }
        // v0.37i: the saveable typed word wears quotes, like the
        // undo offer — his signal that tapping it keeps it in
        // My Words.
        // v0.51i: in tap-word mode the saveable test runs
        // against the TAPPED word (seat 0), not the typing
        // mirror — the shipped rule, aimed at the word he
        // is looking at.
        let saveTarget = tapWord ?? (localWord + editSuffix)
        let saveableIdx = (undoOffer == nil && !saveTarget.isEmpty)
            ? currentSuggestions.firstIndex { isSaveable($0, typed: saveTarget) } : nil
        for (i, chip) in chips.enumerated() {
            if i < currentSuggestions.count {
                if i == 0, undoOffer != nil || markUndoVisible() {
                    chip.setTitle("\"\(currentSuggestions[0])\"", for: .normal)
                } else if i == saveableIdx {
                    chip.setTitle("\"\(currentSuggestions[i])\"", for: .normal)
                } else if tapWord != nil {
                    // v0.51i: tap-word surfaces are final —
                    // his words keep their stored case and
                    // the rest already wear the tapped word's
                    // case pattern; displayForm's shift
                    // re-case must not touch them.
                    chip.setTitle(currentSuggestions[i], for: .normal)
                } else {
                    chip.setTitle(displayForm(currentSuggestions[i]), for: .normal)
                }
                chip.isEnabled = true
                chip.alpha = 1
            } else {
                chip.setTitle("", for: .normal)
                chip.isEnabled = false
                chip.alpha = 0.35
            }
        }
        // v0.21: chip 6 (bottom-right) is the emoji slot, always live.
        let slot = chips[8]
        slot.setTitle(emojiSlot(), for: .normal)
        slot.isEnabled = true
        slot.alpha = 1
    }

    @objc private func chipTapped(_ sender: UIButton) {
        let i = sender.tag
        // v0.51i: capture the tap-word state BEFORE the
        // trigger drops — any chip tap is a keystroke (T1),
        // and the tap-word branch below works from the
        // captured state, not the live one.
        let tapCaptured = tapWord
        let tapCapturedSelection = tapFromSelection
        tapCursorMoved = false
        // v0.35i: in emoji search the chips ARE the search UI —
        // chip 1 (the query) and chip 9 (✕) close it; the middle
        // chips insert their emoji into the document.
        if emojiSearchOn {
            if i == 0 || i == 8 { exitEmojiSearch(); return }
            let idx = i - 1
            if idx < emojiResults.count {
                let e = emojiResults[idx]
                textDocumentProxy.insertText(e)
                recordEmojiUse(e)
                exitEmojiSearch()
            }
            return
        }
        // v0.21: chip 9 is the emoji slot. v0.41i (Brian): when
        // the emoji is his word's own emoji, the tap REPLACES
        // the word (deletes it, inserts the emoji, no space);
        // the fallback emoji just inserts at the cursor, as
        // before. It never learns; it only counts as emoji use.
        if i == 8 {
            let offer = emojiOffer()
            if offer.replace > 0 {
                for _ in 0..<offer.replace { textDocumentProxy.deleteBackward() }
                localWord = ""
            }
            textDocumentProxy.insertText(offer.emoji)
            recordEmojiUse(offer.emoji)
            updateSuggestions()
            return
        }
        // v0.72i (LABLOG entry #45): chip 1 right after
        // a retro-insert is the mark undo — the quoted
        // opening mark. One tap takes it back out and
        // blacklists its frame.
        if i == 0, markUndoVisible() {
            performMarkUndo()
            return
        }
        pendingMarkUndo = nil
        // v0.33i: chip 1 right after a correction is the UNDO
        // offer — his original word, in quotes. One tap swaps the
        // fix back out and the corrector never touches it again.
        if i == 0, let u = undoOffer {
            // v0.58i (diagnostics, spec §2.4 H4): the undo
            // act, recorded BEFORE pendingUndo clears — u
            // IS pendingUndo (see undoOffer), so its pair
            // is the payload, whichever fix kind set it.
            diaryAct("U \(diaryForm(u.original))>\(diaryForm(u.corrected))", undo: true)
            pendingUndo = nil
            // v0.45i: a pair fix's undo bans the folded forms
            // of both original words, not the fold of the
            // two-word string (which could never match again).
            let undoForms = pendingUndoForms
            pendingUndoForms = nil
            // v0.47i: a pair-memory fire's undo carries the
            // pair key instead — it erases and bans the
            // pairing and never touches noCorrect.
            let undoPairKey = pendingPairKey
            pendingPairKey = nil
            // v0.71i (LABLOG entry #41): a pattern fire's
            // undo carries its frame key instead — it
            // blacklists that frame for the pattern stage
            // and never touches noCorrect, so TF/ED judge
            // the word family exactly as before.
            let undoPatternFrame = pendingPatternFrame
            pendingPatternFrame = nil
            for _ in 0..<(u.corrected.count + 1) { textDocumentProxy.deleteBackward() }
            textDocumentProxy.insertText(u.original)
            learn(u.original)
            noteCompleted(u.original)
            if let undoPairKey = undoPairKey {
                pairMemoryBan(key: undoPairKey)
            } else {
                // v0.77i (LABLOG entries #51-#53): a
                // combined undo (the sé+qué co-fire,
                // the sentence-end sweep) can carry
                // several pattern frames, joined by
                // \u{2}, and ED-channel folds beside
                // them — both are honoured. Single-
                // frame undos behave exactly as
                // before: frames only, never the
                // fold-level noCorrect.
                var blacklisted = false
                if let undoPatternFrame = undoPatternFrame {
                    for f in undoPatternFrame.split(separator: "\u{2}") {
                        patternBlacklist.insert(String(f))
                    }
                    wordStore.set(Array(patternBlacklist), forKey: patternBlacklistKey)
                    UserDefaults.standard.set(Array(patternBlacklist), forKey: patternBlacklistKey)
                    blacklisted = true
                }
                if let undoForms = undoForms {
                    for f in undoForms { noCorrect.insert(f) }
                    wordStore.set(Array(noCorrect), forKey: noCorrectKey)
                    UserDefaults.standard.set(Array(noCorrect), forKey: noCorrectKey)
                    blacklisted = true
                }
                if !blacklisted {
                    noCorrect.insert(fold(u.original))
                    wordStore.set(Array(noCorrect), forKey: noCorrectKey)
                    UserDefaults.standard.set(Array(noCorrect), forKey: noCorrectKey)
                }
            }
            textDocumentProxy.insertText(" ")
            lastSpaceAt = Date()
            // v0.70i (LABLOG entry #40): the undo insert is
            // verbatim like a saveable chip — the manual
            // arm is spent and the display re-derives.
            manualOnce = false
            recomputeShift()
            updateSuggestions()
            return
        }
        // v0.51i (Corrector Lab Phase 5): a TAP-WORD chip.
        // This branch sits BEFORE the generic branch's
        // notePairTap call by construction — a tap-word
        // choice NEVER counts as a pair tap (design §3):
        // the "typed" side is an existing, usually valid
        // word, and counting it would pin the chosen
        // sibling to the front of every future typing of
        // that word — the opposite of his intent. The
        // replacement is a plain edit, like his own
        // typing: no notePairTap, no learn, no
        // noteCompleted (no bigram feed, no chain
        // movement), no pendingUndo* (undoing his own
        // deliberate choice would blacklist the word he
        // came FROM), and NO trailing space — the word
        // already has its separator after it, and the
        // double-space courtesy is not armed by an edit.
        if let w = tapCaptured {
            tapWord = nil
            tapFromSelection = false
            guard i < currentSuggestions.count else { return }
            let chosen = currentSuggestions[i]
            if chosen == w {
                // Seat 0 — "keep this word". The only act
                // the shipped bar offers here is the save:
                // an unknown word's quoted chip keeps it in
                // My Words. The text itself does not move.
                var savedWord: String? = nil
                if isSaveable(w, typed: w), !personal.contains(w) {
                    personal.insert(w)
                    wordStore.set(Array(personal), forKey: personalKey)
                    savedWord = w
                    if logEnabled { logEvent(k: "CFG", m: "tap-save \(w)", viewPoint: .zero, frame: nil) }
                }
                // v0.58i (diagnostics, spec §2.4 H5a/H6):
                // a save here is an S act; a keep where an
                // alternative was genuinely offered (and
                // nothing was saved) is a K act. Neither is
                // a completion — the word was already written.
                if let sw = savedWord {
                    diaryAct("S \(sw)", save: true)
                } else if currentSuggestions.contains(where: { $0 != w }) {
                    diaryAct("K \(diaryForm(w))")
                }
                recomputeShift()
                updateSuggestions()
                // The 📌 flash, exactly as the typing
                // path's save shows it.
                if let sw = savedWord {
                    chips[0].setTitle("📌 " + sw, for: .normal)
                    NSObject.cancelPreviousPerformRequests(withTarget: self,
                                                           selector: #selector(refreshBar),
                                                           object: nil)
                    perform(#selector(refreshBar), with: nil, afterDelay: 1.0)
                }
                return
            }
            localWord = ""
            if tapCapturedSelection {
                // A selection is replaced atomically by
                // the insert itself — no deletes, no
                // step-over, nothing else is touched.
                textDocumentProxy.insertText(chosen)
            } else {
                // The shipped step-over, tightened
                // (design §2): if the whole-word
                // verification fails, the tap does
                // NOTHING — the typing path's prefix-only
                // fallback would leave a word fragment
                // behind mid-text, and a no-op beats a
                // mangling.
                if !editSuffix.isEmpty {
                    textDocumentProxy.adjustTextPosition(byCharacterOffset: editSuffix.count)
                }
                guard currentWord() == w else {
                    editSuffix = ""
                    updateSuggestions()
                    return
                }
                editSuffix = ""
                for _ in 0..<w.count { textDocumentProxy.deleteBackward() }
                textDocumentProxy.insertText(chosen)
            }
            lastSpaceAt = nil
            recomputeShift()
            updateSuggestions()
            return
        }
        guard i < currentSuggestions.count else { return }
        // v0.37i (Brian): if the chip he taps IS the word he
        // typed (and no dictionary knows it), the tap also saves
        // it to My Words — see isSaveable.
        let saveable = isSaveable(currentSuggestions[i], typed: localWord + editSuffix)
        // v0.58i (diagnostics, spec §2.4 H2): the typed
        // form and the chosen chip, captured BEFORE the
        // delete step below clears them — the diary's
        // record of this tap is written once, after the
        // completion lands.
        let diaryTyped = localWord + editSuffix
        let diaryChosen = currentSuggestions[i]
        // v0.47i (pair memory): count this correction tap
        // NOW, while the typed form is still intact — the
        // branches above (emoji search, emoji slot, undo)
        // all returned earlier, so only genuine word
        // chips reach this point (design §1).
        notePairTap(typed: localWord + editSuffix, chosen: currentSuggestions[i])
        var savedWord: String? = nil
        var word = currentSuggestions[i]
        // v0.30i: replacing a word he went back INTO — step over the
        // letters after the cursor and eat them too, but ONLY when
        // the step really landed at the word's end (re-read to
        // check); otherwise fall back to the prefix alone.
        var deleteCount = localWord.count
        if !editSuffix.isEmpty {
            textDocumentProxy.adjustTextPosition(byCharacterOffset: editSuffix.count)
            if currentWord() == localWord + editSuffix { deleteCount += editSuffix.count }
            editSuffix = ""
        }
        for _ in 0..<deleteCount { textDocumentProxy.deleteBackward() }
        localWord = ""
        // v0.39i (Brian): the quoted word is VERBATIM — what he
        // typed is what gets inserted and saved. v0.38i turned
        // his lowercase "rumir" into "Rumir" because this shift
        // re-case ran on it (shift was pending at the tap) —
        // mid-sentence that is even grammatically wrong, his
        // words. Normal chips keep the re-case; his own word
        // never gets it.
        if !saveable, shift != .off {
            word = word.prefix(1).uppercased() + word.dropFirst()
        }
        // v0.70i (LABLOG entry #40): a chip completion
        // spends the manual arm (generic and saveable
        // alike); the recompute after the trailing space
        // is what stops the saveable chip's arm dangling
        // into the next word (the v0.39i leftover).
        manualOnce = false
        textDocumentProxy.insertText(word)
        if EmojiData.wordEmojiValues.contains(word) {
            // v0.20: an emoji offer is not a word — never learn it or
            // feed it to the bigrams; count it as emoji use instead,
            // so it can climb into ⭐ Top like any tapped emoji.
            recordEmojiUse(word)
        } else {
            learn(word)
            noteCompleted(word)   // v0.6: a tapped chip also completes a word
            // v0.37i: his tap on his own unknown word saves it to
            // My Words (personal), so it is suggested from the
            // first letters next time, like Gorito or Chumaleee.
            if saveable && !personal.contains(word) {
                personal.insert(word)
                wordStore.set(Array(personal), forKey: personalKey)
                savedWord = word
                if logEnabled { logEvent(k: "CFG", m: "tap-save \(word)", viewPoint: .zero, frame: nil) }
            }
        }
        // v0.58i (diagnostics, spec §2.4 H2): what this
        // chip tap did, recorded once. A save rides a
        // .none completion (he kept his own word) plus an
        // S act; a real correction — the chosen chip is
        // not his typed form folded, nor its completion,
        // nor an emoji offer — is a C (.chip: his hand,
        // not the corrector's); anything else completed
        // as chosen (.none).
        if let sw = savedWord {
            diaryComplete(typed: diaryTyped, final: sw, kind: .none)
            diaryAct("S \(sw)", save: true)
        } else if diaryChosen.lowercased() != diaryTyped.lowercased(),
                  !diaryChosen.lowercased().hasPrefix(diaryTyped.lowercased()),
                  !EmojiData.wordEmojiValues.contains(word) {
            // v0.72i (LABLOG entry #44): the C test is
            // diacritic-sensitive — tapping the
            // accented twin IS a correction (his hand
            // chose the tilde); the lowercased prefix
            // exclusion still keeps plain completions
            // at .none.
            diaryComplete(typed: diaryTyped, final: diaryChosen, kind: .chip)
        } else {
            diaryComplete(typed: diaryTyped, final: diaryChosen, kind: .none)
        }
        // v0.19 (Brian): the trailing space is BACK — he asked for the
        // old pattern again. The v0.7 objection (a space before the
        // punctuation typed next) is already handled: insertTextSmart
        // eats the space before . , ; : ! ? so "palabra!" stays hugged.
        textDocumentProxy.insertText(" ")
        lastSpaceAt = Date()   // v0.30i: the chip's space is space #1 for double-space -> ". "
        recomputeShift()
        updateSuggestions()
        // v0.37i: a saved word flashes its 📌, like a pin, so he
        // SEES the tap kept it.
        if let sw = savedWord {
            chips[0].setTitle("📌 " + sw, for: .normal)
            NSObject.cancelPreviousPerformRequests(withTarget: self,
                                                   selector: #selector(refreshBar),
                                                   object: nil)
            perform(#selector(refreshBar), with: nil, afterDelay: 1.0)
        }
    }

    // MARK: - v0.51i: tap-a-word alternatives (Corrector Lab Phase 5)
    //
    // Brian's field report (2026-12-05): he taps a word
    // already written to fix it — "lo natural es tocar la
    // palabra que quieres cambiar" — and the bar, a
    // TYPING bar, offered nothing for it. This mode is
    // the bar's second question: the cursor (or a
    // selection) rests on a FINISHED word, and the bar
    // holds its alternatives — never its continuations.
    // Design: corrector-lab/tap_word_design.md;
    // simulation: tap_word_sim.py (headlines 10/10;
    // healthy tapped words 99.1% ES / 99.7% EN clean).
    // Nothing in this mode is ever applied: the guards
    // bind what the keyboard APPLIES, not what it may
    // show him.

    /// A single letter-run of at least 2 letters — the
    /// shape a SELECTED word must have to arm the mode
    /// (trigger T2's selection form). A selection holding
    /// a space, a digit or an apostrophe is a phrase or
    /// a fragment, not a word.
    private func tapIsLetterRun(_ s: String) -> Bool {
        s.count >= 2 && s.allSatisfy { $0.isLetter }
    }

    /// The trigger (design T1–T4). A single-word
    /// selection is the strongest signal and needs no
    /// flag — text is selected only by his hand. The
    /// cursor form needs the T1 flag (tapCursorMoved),
    /// a whole bounded word of >= 2 letters at the
    /// cursor, and no other bar tenant: the undo offer
    /// (checked here; mutually exclusive with this mode
    /// by construction, since it needs localWord and
    /// editSuffix empty) and the emoji search (excluded
    /// by updateSuggestions' branch order before this is
    /// ever called).
    private func tapWordCandidate() -> (word: String, fromSelection: Bool)? {
        if undoOffer != nil { return nil }   // T4
        if let sel = textDocumentProxy.selectedText, tapIsLetterRun(sel) {
            return (sel, true)
        }
        guard tapCursorMoved else { return nil }   // T1
        let prefix = currentWord()
        let suffix = wordSuffix()
        let w = prefix + suffix
        guard w.count >= 2 else { return nil }   // T2
        // T3: bounded. The character flanking the word
        // must not make it a fragment of a larger token:
        // a digit on either side ("v0.49i"), or an
        // apostrophe / hyphen joining it to another
        // letter run ("don't", "bien-être"), disarms it.
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        let after = textDocumentProxy.documentContextAfterInput ?? ""
        func joined(_ flank: Character?, _ beyond: Character?) -> Bool {
            guard let f = flank else { return false }   // a text edge is bounded
            if f.isNumber { return true }
            if f == "'" || f == "\u{2019}" || f == "-" {
                return beyond?.isLetter == true
            }
            return false
        }
        let b = before.dropLast(prefix.count)
        if joined(b.last, b.dropLast().last) { return nil }
        let a = after.dropFirst(suffix.count)
        if joined(a.first, a.dropFirst().first) { return nil }
        return (w, false)
    }

    /// The sim's _case_like: a dictionary surface wears
    /// the tapped word's case pattern — ALL-CAPS stays
    /// ALL-CAPS, an initial capital is inherited, a
    /// lowercase word's offers stay lowercase.
    private func tapCaseLike(_ surface: String, like w: String) -> String {
        if w.count >= 2 && w == w.uppercased() { return surface.uppercased() }
        if let f = w.first, f.isUppercase {
            return surface.prefix(1).uppercased() + surface.dropFirst()
        }
        return surface
    }

    /// Best (lowest) dictionary rank of a folded form
    /// across both lists — the twins' ordering rule.
    private func tapDictRank(_ foldedForm: String) -> Int {
        var best = Int.max
        if let i = foldedES.firstIndex(of: foldedForm) { best = min(best, i) }
        if let i = foldedEN.firstIndex(of: foldedForm) { best = min(best, i) }
        return best
    }

    /// The correction channel's candidate scan:
    /// autoFixDetailed's own gathering — seeds, My Words,
    /// backed learned words, and the three pool bands
    /// (top-6000, the full-list omission band, the
    /// 6,000–30,000 substitution band) — with the verdict
    /// removed: ranked by score, one entry per folded
    /// form, best score kept. The margin gate is the one
    /// thing deliberately left out (design §2): in this
    /// mode nothing is applied, so the human is the
    /// margin — which is why "habiedo" can lead with
    /// "habiendo", the fix the corrector itself refuses.
    private func tapCorrectionCandidates(for w: String, folded fw: String) -> [String] {
        var scored: [(word: String, score: Double)] = []
        func consider(_ surface: String, _ base: Double) {
            let cf = fold(surface)
            guard cf != fw, !(cf.hasPrefix(fw) && cf.count > fw.count + 1),
                  let cost = editCostOne(fw, cf) else { return }
            scored.append((surface, base - cost))
        }
        for seed in seedWords { consider(seed, 95) }
        for p in personal { consider(p, 90) }
        for (surface, count) in learned {
            let sf = fold(surface)
            let backed = foldedESSet.contains(sf) || foldedENSet.contains(sf)
            guard backed || count >= 5 else { continue }
            consider(surface, 55 + min(25, Double(2 * count)))
        }
        let lists: [[String]] = lang == "en" ? [WordLists.en]
            : lang == "bi" ? [WordLists.es, WordLists.en]
            : [WordLists.es]
        for list in lists {
            for (rank, word) in list.prefix(6000).enumerated() {
                consider(word, 40.0 * (1.0 - Double(rank) / Double(list.count)))
            }
            for (rank, word) in list.enumerated() where rank >= 6000 {
                guard word.count == fw.count + 1 else { continue }
                consider(word, 40.0 * (1.0 - Double(rank) / Double(list.count)))
            }
            for (rank, word) in list.enumerated() where rank >= 6000 && rank < 30000 {
                guard word.count == fw.count else { continue }
                let cf = fold(word)
                guard cf.count == fw.count else { continue }
                var diffs = 0
                for (a, b) in zip(fw, cf) where a != b {
                    diffs += 1
                    if diffs > 1 { break }
                }
                guard diffs == 1 else { continue }
                consider(word, 40.0 * (1.0 - Double(rank) / Double(list.count)))
            }
        }
        var best: [String: (word: String, score: Double)] = [:]
        for e in scored {
            let f = fold(e.word)
            if let cur = best[f], cur.score >= e.score { continue }
            best[f] = e
        }
        return best.values
            .sorted { $0.score != $1.score ? $0.score > $1.score : $0.word < $1.word }
            .map { $0.word }
    }

    /// The tap-a-word bar (design §2), in seat order:
    /// the word itself; pair memory's target (read-only,
    /// rail R2 respected); My Words one edit away, then
    /// the seeds' — cheapest edit first, stored case
    /// kept, so Gorita's bar holds Gorito; the tilde
    /// twins (accent-sibling group, twin class, patch/fix
    /// targets, pattern 1's pair partner), ranked by
    /// dictionary rank; one-edit corrections, ONLY for a
    /// word no list knows and only from 3 letters up,
    /// top 3, no margin gate; and a case variant last.
    /// Never a completion. Dedup is by exact surface,
    /// never by fold — twins and case variants are
    /// fold-equal to the word by definition, and a
    /// fold-keyed dedup silently swallows the whole twin
    /// channel (the sim's measured trap); the fold-equal
    /// exclusions live inside the channels instead.
    private func tapAlternatives(for w: String) -> [String] {
        let fw = fold(w)
        var bar: [String] = []
        func offer(_ surface: String) {
            if bar.contains(surface) || bar.count >= 8 { return }
            bar.append(surface)
        }
        let known = isKnownWord(w)
        // Seat 0: the word itself, verbatim. (The
        // rendering quotes it — tap-to-save — exactly
        // when the shipped isSaveable rule does.)
        offer(w)
        // Pair memory's target, read-only. Rail R2: a My
        // Words typed form is never pair-boosted — the
        // sibling channel below is its road.
        if !personal.contains(where: { fold($0) == fw }),
           let hit = pairBest(forFold: fw), fold(hit.surface) != fw {
            offer(hit.surface)
        }
        // Siblings at one edit: My Words first (his
        // words are king), then the seeds.
        for group in [Array(personal), seedWords] {
            var sibs: [(cost: Double, surface: String)] = []
            for cand in group {
                let cf = fold(cand)
                if cf == fw { continue }
                if let cost = editCostOne(fw, cf) {
                    sibs.append((cost, cand))
                }
            }
            for s in sibs.sorted(by: {
                $0.cost != $1.cost ? $0.cost < $1.cost : $0.surface < $1.surface
            }) {
                offer(s.surface)
            }
        }
        // Tilde twins, ranked by dictionary rank.
        var twins = Set<String>()
        for s in foldedSiblings[fw] ?? [] where s != w { twins.insert(s) }
        if let t = BigramData.twinClass[fw], t != w { twins.insert(t) }
        // v0.81i (LABLOG entry #57): the paradigm
        // twins join the tap-word twin set — a
        // tapped "fallo" offers falló.
        if let t = BigramData.paradigmTwin[fw], t != w { twins.insert(t) }
        if let t = tildePatch(for: w, folded: fw), t != w { twins.insert(t) }
        if let t = tildeFix(for: w, folded: fw), t != w { twins.insert(t) }
        if let pair = BigramData.twinPairs[fw] {
            // Pattern 1's pair table is the only source
            // that holds "arregle" — the frequency lists
            // never contained it (entry #12's data defect).
            if pair.pret != w { twins.insert(pair.pret) }
            if pair.subj != w { twins.insert(pair.subj) }
        }
        for t in twins.sorted(by: {
            let ra = tapDictRank(fold($0)), rb = tapDictRank(fold($1))
            return ra != rb ? ra < rb : $0 < $1
        }) {
            offer(tapCaseLike(t, like: w))
        }
        // Corrections: only a word no list knows, only
        // from 3 letters up, top 3, NO margin gate.
        if !known && w.count >= 3 {
            for surface in tapCorrectionCandidates(for: w, folded: fw).prefix(3) {
                offer(tapCaseLike(surface, like: w))
            }
        }
        // Case variant, last seat: undoing a capital is
        // a real edit; inventing one is the shift key's
        // job while typing, so a lowercase word gets none.
        if w.count >= 2 && w == w.uppercased() {
            offer(w.prefix(1).uppercased() + w.dropFirst().lowercased())
            offer(w.lowercased())
        } else if w.count >= 2, let f = w.first, f.isUppercase,
                  w.dropFirst() == w.dropFirst().lowercased() {
            offer(w.lowercased())
        }
        return bar
    }

    // MARK: - v0.6: bigrams, personal dictionary, words manager

    /// A word was completed: count the pair (previous → this) so the
    /// bar can predict HIS next word, and remember it as the previous.
    private func noteCompleted(_ word: String) {
        if let prev = lastCompletedWord?.lowercased(), !prev.isEmpty,
           prev != word.lowercased(),
           // v0.37i (Brian): pairs are learned only when BOTH
           // words are known. An unknown word is never remembered
           // on its own — it enters through his tap, or not at all.
           isKnownWord(prev), isKnownWord(word) {
            var followers = bigrams[prev] ?? [:]
            followers[word, default: 0] += 1
            bigrams[prev] = followers
            if bigrams.count > 900 {   // prune one-hit wonders
                bigrams = bigrams.filter { $0.value.values.reduce(0, +) > 1 }
            }
            markStoreDirty()
        }
        lastCompletedWord = word
    }

    /// Long-press on a suggestion chip: pin the word as personal.
    @objc private func chipLongPressed(_ gesture: UILongPressGestureRecognizer) {
        guard !emojiSearchOn, gesture.state == .began,
              let chip = gesture.view as? UIButton,
              chip.tag < currentSuggestions.count else { return }
        let word = currentSuggestions[chip.tag]
        personal.insert(word)
        wordStore.set(Array(personal), forKey: personalKey)
        if logEnabled { logEvent(k: "CFG", m: "pin-word", viewPoint: .zero, frame: nil) }
        chip.setTitle("📌 " + word, for: .normal)
        NSObject.cancelPreviousPerformRequests(withTarget: self,
                                               selector: #selector(refreshBar),
                                               object: nil)
        perform(#selector(refreshBar), with: nil, afterDelay: 1.0)
    }

    /// Every word the keyboard treats as his: pinned first, then
    /// learned by frequency.
    private func allPersonalWords() -> [String] {
        // v0.34i (Brian): My Words lists ONLY the words he saves
        // himself — pinned or added by hand (Gorito, Chumaleee,
        // Muse...). The invisible learning no longer floods it:
        // this page went from 42 pages of "le, it, and, my" back
        // to one short list that is actually his.
        return personal.sorted { $0.lowercased() < $1.lowercased() }
    }

    @objc private func wordsPanelTapped() {
        wordsPage = 0
        showWordsPanel()
    }

    /// The words manager, inside the panel strips: a page of his words
    /// (tap one to DELETE it — that's how a badly-learned word dies)
    /// plus page navigation. Pinning happens by long-pressing a chip.
    private func showWordsPanel() {
        let words = allPersonalWords()
        let pageSize = 5
        let pages = max(1, (words.count + pageSize - 1) / pageSize)
        wordsPage = min(max(wordsPage, 0), pages - 1)
        for arranged in variantStrip.arrangedSubviews {
            variantStrip.removeArrangedSubview(arranged)
            arranged.removeFromSuperview()
        }
        if words.isEmpty {
            let b = stripButton("(no words yet)", #selector(wordsPanelTapped))
            b.isEnabled = false
            variantStrip.addArrangedSubview(b)
        } else {
            for (i, w) in words.enumerated()
            where i >= wordsPage * pageSize && i < wordsPage * pageSize + pageSize {
                let b = stripButton((personal.contains(w) ? "📌 " : "") + w,
                                    #selector(wordChipTapped(_:)))
                b.tag = i
                variantStrip.addArrangedSubview(b)
            }
        }
        let close = UIButton(type: .system)
        close.setTitle("✕", for: .normal)
        close.titleLabel?.font = .systemFont(ofSize: 18, weight: .bold)
        close.setTitleColor(.label, for: .normal)
        close.backgroundColor = .tertiarySystemBackground
        close.layer.cornerRadius = 8
        close.addTarget(self, action: #selector(hideVariants), for: .touchUpInside)
        variantStrip.addArrangedSubview(close)
        for arranged in panelStrip.arrangedSubviews {
            panelStrip.removeArrangedSubview(arranged)
            arranged.removeFromSuperview()
        }
        panelStrip.addArrangedSubview(stripButton("⬅", #selector(wordsPrevTapped)))
        let info = stripButton("Page \(wordsPage + 1)/\(pages) — tap a word to delete it",
                                #selector(wordsPanelTapped))
        info.isEnabled = false
        panelStrip.addArrangedSubview(info)
        panelStrip.addArrangedSubview(stripButton("➡", #selector(wordsNextTapped)))
        panelStrip.isHidden = false
        variantStrip.isHidden = false
        heightConstraint.constant = kbBaseHeight + 106
    }

    // v0.12: these two handlers, born with the old 5-per-page panel,
    // now page the big words editor (18 per page).
    @objc private func wordsPrevTapped() {
        if wordsPage > 0 { wordsPage -= 1 }
        if wordsOpen { buildKeyboard() } else { showWordsPanel() }
    }

    @objc private func wordsNextTapped() {
        // v0.19: this counted only PINNED words (personal) while the
        // editor lists pinned + learned — with 5 pinned it capped the
        // pager at 1 page and the arrow looked dead on a 25-page list.
        let pages = max(1, (allPersonalWords().count + 17) / 18)
        if wordsPage < pages - 1 { wordsPage += 1 }
        if wordsOpen { buildKeyboard() } else { showWordsPanel() }
    }

    @objc private func wordChipTapped(_ sender: UIButton) {
        let words = allPersonalWords()
        guard sender.tag < words.count else { return }
        let w = words[sender.tag]
        learned[w] = nil
        learnedFolded[w] = nil
        wordStore.set(learned, forKey: learnedKey)
        if personal.contains(w) {
            personal.remove(w)
            wordStore.set(Array(personal), forKey: personalKey)
        }
        if logEnabled { logEvent(k: "CFG", m: "word-del", viewPoint: .zero, frame: nil) }
        showWordsPanel()
    }

    // MARK: - Touch logger (V1.9 — Brian's idea, 2026-11-12)
    //
    // Five versions of guessing his thumb drift were enough: MEASURE it.
    // v0.61i (Brian): recording is ALWAYS ON — no switch; if he had
    // to remember one, the deep test would lose exactly the data it
    // exists for. Every commit is
    // logged as one JSON line: epoch-ms, key, method (tap /
    // rescue / down-fn / miss), the touch point and the key's
    // frame, in keyboard-view points. The lines live in bk_taps_v1,
    // in the keyboard's own store beside the diary (the app cannot
    // read it — App Groups wall), so they leave the phone only when
    // Brian taps a copy button himself (📋 Data in the Words editor
    // since v0.62i; the log panel's own Copy is gone) and pastes the
    // result to Muse. FIFO-capped at 5,000 events. His SwiftKey
    // warning stands: this is a measuring instrument, not an
    // invisible auto-tuner — any hit-zone warping
    // must first prove itself in the suite data.

    private let logOnKey = "bk_log_on_v1"   // legacy: the rescue list still names it
    /// v0.61i: ALWAYS true — the recording has no switch any
    /// more (Brian's call, 2026-12-05). bk_log_on_v1 is never
    /// read again; a stale value on the phone is ignored.
    private let logEnabled = true
    // v0.2 Speed Lab toggles (log panel, strip 2). Both default ON;
    // Brian flips them to isolate what each feature costs at speed.
    private let popupKey = "bk_popup_v1"
    private let suggKey = "bk_sugg_v1"
    private lazy var popupEnabled: Bool = settingBool(popupKey, default: true)
    private lazy var suggEnabled: Bool = settingBool(suggKey, default: true)
    /// v0.61i: the recording's persistent home — the same JSON
    /// lines, in the bk_ store family beside the diary,
    /// FIFO-capped at 5,000. (Pre-v0.61i the lines went to a
    /// bk_touchlog.jsonl file in Documents; that file is
    /// legacy now and is simply left alone.)
    private let tapsKey = "bk_taps_v1"
    private lazy var tapsLines: [String] = wordStore.stringArray(forKey: tapsKey) ?? []
    /// Events appended since the last persist (the v0.2 batch
    /// discipline: never a store write per touch).
    private var tapsDirty = 0
    private var logCount = 0

    private func keyLabel(_ key: KeyButton) -> String {
        key.accessibilityLabel ?? key.title(for: .normal) ?? "?"
    }

    private func touchDownObserved(_ key: KeyButton, windowPoint: CGPoint) {
        guard logEnabled else { return }
        let isTyping = typingKeys.contains { $0 === key }
        logEvent(k: keyLabel(key), m: isTyping ? "tap" : "down-fn",
                 viewPoint: view.convert(windowPoint, from: nil),
                 frame: key.convert(key.bounds, to: view))
    }

    private func logEvent(k: String, m: String, viewPoint: CGPoint, frame: CGRect?) {
        let t = Int(Date().timeIntervalSince1970 * 1000)
        let safeK = k.replacingOccurrences(of: "\\", with: "\\\\")
                     .replacingOccurrences(of: "\"", with: "\\\"")
        var line = "{\"t\":\(t),\"k\":\"\(safeK)\",\"m\":\"\(m)\",\"x\":\(Int(viewPoint.x.rounded())),\"y\":\(Int(viewPoint.y.rounded()))"
        if let f = frame {
            line += ",\"f\":[\(Int(f.origin.x.rounded())),\(Int(f.origin.y.rounded())),\(Int(f.size.width.rounded())),\(Int(f.size.height.rounded()))]"
        }
        line += "}\n"
        appendLogLine(line)
    }

    /// v0.2: events accumulate in MEMORY and the store is written
    /// in batches of 40 — writing every single touch synchronously
    /// taxed the very typing being measured. v0.61i: the batch
    /// lands in bk_taps_v1 (flushLog also runs on
    /// viewWillDisappear and before either copy), never per touch.
    private func appendLogLine(_ line: String) {
        // logEvent terminates each line with "\n" (the old file
        // format); the store keeps clean lines, exports re-join.
        tapsLines.append(line.hasSuffix("\n") ? String(line.dropLast()) : line)
        tapsDirty += 1
        if tapsLines.count > 5000 {
            tapsLines.removeFirst(tapsLines.count - 5000)   // FIFO cap
        }
        logCount = tapsLines.count
        if tapsDirty >= 40 { flushLog() }
    }

    /// Persist the recording (bk_taps_v1) — snapshot
    /// on main, write on the store queue (v0.79i).
    private func flushLog() {
        guard tapsDirty > 0 else { return }
        tapsDirty = 0
        let linesSnap = tapsLines
        let store = wordStore, tk = tapsKey
        storeQueue.async { store.set(linesSnap, forKey: tk) }
    }

    // MARK: Log panel (long-press 123)

    /// Set when the log panel opens: the mode key's own touchUpInside
    /// fires when the long-press is released, and it must NOT switch
    /// pages and tear the panel down. Consumed once by the mode actions.
    private var logPanelJustOpened = false

    @objc private func logPanelPressed(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began else { return }
        logPanelJustOpened = true
        showLogPanel()
    }

    private func stripButton(_ title: String, _ action: Selector) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        b.titleLabel?.adjustsFontSizeToFitWidth = true   // v0.4: no more "…do: SÍ"
        b.titleLabel?.minimumScaleFactor = 0.6
        b.setTitleColor(.label, for: .normal)
        b.backgroundColor = .systemOrange.withAlphaComponent(0.30)
        b.layer.cornerRadius = 8
        b.addTarget(self, action: action, for: .touchUpInside)
        return b
    }

    private func showLogPanel() {
        logCount = tapsLines.count
        for arranged in variantStrip.arrangedSubviews {
            variantStrip.removeArrangedSubview(arranged)
            arranged.removeFromSuperview()
        }
        // v0.61i: no Recording toggle here any more — the
        // recording is always on. v0.62i (Brian): no Copy /
        // Erase here either — the data leaves through the
        // Words editor's single 📋 Data button, and its
        // 🗑 Data is the diagnostics family's only clear.
        // v0.63i (Brian): a 📋 Data button HERE too, just
        // left of the language flip — long-press 123 already
        // opens this panel, so exporting no longer needs the
        // trip into the Words editor. Same handler, same
        // combined copy (diary + taps).
        variantStrip.addArrangedSubview(stripButton("📋 Data", #selector(dataCopyTapped)))
        variantStrip.addArrangedSubview(stripButton(
            lang == "en" ? "🌐 EN" : lang == "bi" ? "🌐 ES+EN" : "🌐 ES", #selector(langToggleTapped)))
        variantStrip.addArrangedSubview(stripButton("🎨 Editor", #selector(editorTapped)))
        let close = UIButton(type: .system)
        close.setTitle("✕", for: .normal)
        close.titleLabel?.font = .systemFont(ofSize: 18, weight: .bold)
        close.setTitleColor(.label, for: .normal)
        close.backgroundColor = .tertiarySystemBackground
        close.layer.cornerRadius = 8
        close.addTarget(self, action: #selector(hideVariants), for: .touchUpInside)
        variantStrip.addArrangedSubview(close)

        // v0.11 (Brian): the switches moved INTO the visual editor
        // (next button) — the app's Opciones page could not reach the
        // keyboard without the shared drawer. This panel keeps the
        // language flip and the way into the editor (the log tools
        // left in v0.62i — see the note above).
        panelStrip.isHidden = true
        variantStrip.isHidden = false
        heightConstraint.constant = kbBaseHeight + 47
        flashBar(versionMarker, "")
    }

    @objc private func popupToggleTapped() {
        popupEnabled.toggle()
        UserDefaults.standard.set(popupEnabled, forKey: popupKey)
        if !popupEnabled { hidePopup() }
        if logEnabled { logEvent(k: "CFG", m: popupEnabled ? "popup-on" : "popup-off", viewPoint: .zero, frame: nil) }
        showLogPanel()
    }

    @objc private func suggToggleTapped() {
        suggEnabled.toggle()
        UserDefaults.standard.set(suggEnabled, forKey: suggKey)
        if logEnabled { logEvent(k: "CFG", m: suggEnabled ? "sugg-on" : "sugg-off", viewPoint: .zero, frame: nil) }
        updateSuggestions()
        showLogPanel()
    }

    /// v0.9 (Brian): the panel's one surviving switch — the language.
    @objc private func langToggleTapped() {
        // v0.21 (Brian): THREE modes — ES, EN, and ES+EN bilingual,
        // because he mixes both constantly in the same messages.
        lang = lang == "es" ? "en" : lang == "en" ? "bi" : "es"
        wordStore.set(lang, forKey: langKey)
        UserDefaults.standard.set(lang, forKey: langKey)
        if logEnabled { logEvent(k: "CFG", m: "lang-" + lang, viewPoint: .zero, frame: nil) }
        updateSuggestions()
        showLogPanel()   // rebuild so the label shows the new language
    }


    // MARK: - v0.11 Visual editor (Brian)

    @objc private func editorTapped() {
        edPrudent = prudentEnabled; edPopup = popupEnabled
        edSugg = suggEnabled
        edH = keyRowH; edGap = keyGap; edBorders = bordersOn
        edEnter = enterKeyOn
        edDismiss = dismissMode
        edFont = keyFont; edTheme = themeName; edHaptic = spaceHaptic
        edChipFont = chipFont
        edLang = lang
        editorOpen = true
        buildKeyboard()
    }

    private func editorRow(_ height: CGFloat) -> UIStackView {
        let row = UIStackView()
        row.axis = .horizontal
        row.distribution = .fill
        row.spacing = 6
        row.heightAnchor.constraint(equalToConstant: height).isActive = true
        mainStack.addArrangedSubview(row)
        return row
    }

    private func editorLabel(_ text: String, size: CGFloat = 15) -> UILabel {
        let l = UILabel()
        l.text = text
        l.font = .systemFont(ofSize: size, weight: .medium)
        l.textColor = .label
        return l
    }

    private func editorPill(_ title: String, on: Bool, action: Selector) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle("\(title): \(on ? "YES" : "NO")", for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        b.setTitleColor(.label, for: .normal)
        b.backgroundColor = on ? UIColor.systemTeal.withAlphaComponent(0.35)
                               : .tertiarySystemBackground
        b.layer.cornerRadius = 8
        b.addTarget(self, action: action, for: .touchUpInside)
        return b
    }

    private func buildEditor() {
        let head = editorRow(38)
        let title = editorLabel("🎨 Visual editor")
        title.font = .systemFont(ofSize: 17, weight: .bold)
        head.addArrangedSubview(title)
        let close = UIButton(type: .system)
        close.setTitle("✕", for: .normal)
        close.titleLabel?.font = .systemFont(ofSize: 18, weight: .bold)
        close.setTitleColor(.label, for: .normal)
        close.backgroundColor = .tertiarySystemBackground
        close.layer.cornerRadius = 8
        close.widthAnchor.constraint(equalToConstant: 44).isActive = true
        close.addTarget(self, action: #selector(editorCloseTapped), for: .touchUpInside)
        head.addArrangedSubview(close)

        let sw1 = editorRow(40)
        sw1.distribution = .fillEqually
        sw1.addArrangedSubview(editorPill("Corrector", on: edPrudent, action: #selector(edTogglePrudent)))
        sw1.addArrangedSubview(editorPill("Popup", on: edPopup, action: #selector(edTogglePopup)))
        let sw2 = editorRow(40)
        sw2.distribution = .fillEqually
        sw2.addArrangedSubview(editorPill("Suggestions", on: edSugg, action: #selector(edToggleSugg)))

        let sH = editorRow(44)
        let lH = editorLabel("Key size")
        lH.widthAnchor.constraint(equalToConstant: 86).isActive = true
        sH.addArrangedSubview(lH)
        let sliderH = UISlider()
        sliderH.minimumValue = 46; sliderH.maximumValue = 66
        sliderH.value = Float(edH)
        sliderH.addTarget(self, action: #selector(edHeightChanged(_:)), for: .valueChanged)
        sH.addArrangedSubview(sliderH)
        editorHLabel = editorLabel("\(Int(edH))")
        editorHLabel!.widthAnchor.constraint(equalToConstant: 30).isActive = true
        sH.addArrangedSubview(editorHLabel!)

        let sG = editorRow(44)
        let lG = editorLabel("Gap")
        lG.widthAnchor.constraint(equalToConstant: 86).isActive = true
        sG.addArrangedSubview(lG)
        let sliderG = UISlider()
        sliderG.minimumValue = 0; sliderG.maximumValue = 6
        sliderG.value = Float(edGap)
        sliderG.addTarget(self, action: #selector(edGapChanged(_:)), for: .valueChanged)
        sG.addArrangedSubview(sliderG)
        editorGapLabel = editorLabel("\(Int(edGap))")
        editorGapLabel!.widthAnchor.constraint(equalToConstant: 30).isActive = true
        sG.addArrangedSubview(editorGapLabel!)

        // v0.18 (Brian's picks): letter size, theme, space haptic.
        let sF = editorRow(44)
        let lF = editorLabel("Letter size")
        lF.widthAnchor.constraint(equalToConstant: 86).isActive = true
        sF.addArrangedSubview(lF)
        let sliderF = UISlider()
        sliderF.minimumValue = 18; sliderF.maximumValue = 30
        sliderF.value = Float(edFont)
        sliderF.addTarget(self, action: #selector(edFontChanged(_:)), for: .valueChanged)
        sF.addArrangedSubview(sliderF)
        editorFontLabel = editorLabel("\(Int(edFont))")
        editorFontLabel!.widthAnchor.constraint(equalToConstant: 30).isActive = true
        sF.addArrangedSubview(editorFontLabel!)

        let sw4 = editorRow(40)
        sw4.distribution = .fillEqually
        sw4.addArrangedSubview(editorCyclePill("Theme: \(themeLabel(edTheme))", action: #selector(edCycleTheme)))
        sw4.addArrangedSubview(editorCyclePill("Haptic: \(hapticLabel(edHaptic))", action: #selector(edCycleHaptic)))

        // v0.21 (Brian): language mode — ES, EN, or bilingual.
        let swLang = editorRow(40)
        swLang.distribution = .fillEqually
        swLang.addArrangedSubview(editorCyclePill("Language: \(langLabel(edLang))", action: #selector(edCycleLang)))

        // v0.19 (Brian): the suggestion chips get their OWN size setting.
        let sC = editorRow(44)
        let lC = editorLabel("Chip size")
        lC.widthAnchor.constraint(equalToConstant: 86).isActive = true
        sC.addArrangedSubview(lC)
        let sliderC = UISlider()
        sliderC.minimumValue = 13; sliderC.maximumValue = 24
        sliderC.value = Float(edChipFont)
        sliderC.addTarget(self, action: #selector(edChipFontChanged(_:)), for: .valueChanged)
        sC.addArrangedSubview(sliderC)
        editorChipFontLabel = editorLabel("\(Int(edChipFont))")
        editorChipFontLabel!.widthAnchor.constraint(equalToConstant: 30).isActive = true
        sC.addArrangedSubview(editorChipFontLabel!)

        let sw3 = editorRow(40)
        sw3.distribution = .fillEqually
        sw3.addArrangedSubview(editorPill("Enter", on: edEnter, action: #selector(edToggleEnter)))
        sw3.addArrangedSubview(editorPill("Borders", on: edBorders, action: #selector(edToggleBorders)))
        sw3.addArrangedSubview(editorPill("Hide: \(dismissLabel(edDismiss))", on: edDismiss != 3, action: #selector(edCycleDismiss)))

        editorPreview = UIStackView()
        editorPreview!.axis = .horizontal
        editorPreview!.distribution = .fillEqually
        editorPreview!.spacing = edGap
        editorPreview!.heightAnchor.constraint(equalToConstant: edH).isActive = true
        mainStack.addArrangedSubview(editorPreview!)
        refillEditorPreview()

        let bottom = editorRow(44)
        bottom.distribution = .fillEqually
        let words = UIButton(type: .system)
        words.setTitle("📖 Words", for: .normal)
        words.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        words.setTitleColor(.label, for: .normal)
        words.backgroundColor = keyColor
        words.layer.cornerRadius = 8
        words.addTarget(self, action: #selector(editorWordsTapped), for: .touchUpInside)
        bottom.addArrangedSubview(words)
        let done = UIButton(type: .system)
        done.setTitle("\u{2713} Done", for: .normal)
        done.titleLabel?.font = .systemFont(ofSize: 15, weight: .bold)
        done.setTitleColor(.white, for: .normal)
        done.backgroundColor = .systemTeal
        done.layer.cornerRadius = 8
        done.addTarget(self, action: #selector(editorDoneTapped), for: .touchUpInside)
        bottom.addArrangedSubview(done)

        heightConstraint.constant = kbBaseHeight + 314
    }

    private func themeLabel(_ t: String) -> String {
        switch t {
        case "light": return "Light"
        case "dark": return "Dark"
        case "contrast": return "Contrast"
        default: return "Auto"
        }
    }

    private func hapticLabel(_ h: Int) -> String {
        h == 0 ? "Soft" : (h == 1 ? "Medium" : "Strong")
    }

    private func editorCyclePill(_ title: String, action: Selector) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        b.setTitleColor(.label, for: .normal)
        b.backgroundColor = .tertiarySystemBackground
        b.layer.cornerRadius = 8
        b.addTarget(self, action: action, for: .touchUpInside)
        return b
    }

    @objc private func edCycleTheme() {
        edTheme = edTheme == "auto" ? "light"
            : edTheme == "light" ? "dark"
            : edTheme == "dark" ? "contrast" : "auto"
        buildKeyboard()
    }

    private func langLabel(_ l: String) -> String {
        l == "en" ? "EN" : l == "bi" ? "ES+EN" : "ES"
    }

    @objc private func edCycleLang() {
        edLang = edLang == "es" ? "en" : edLang == "en" ? "bi" : "es"
        buildKeyboard()
    }

    @objc private func edCycleHaptic() {
        edHaptic = (edHaptic + 1) % 3
        buildKeyboard()
    }

    @objc private func edFontChanged(_ sender: UISlider) {
        edFont = CGFloat(Int(sender.value.rounded()))
        editorFontLabel?.text = "\(Int(edFont))"
        refillEditorPreview()
    }

    @objc private func edChipFontChanged(_ sender: UISlider) {
        edChipFont = CGFloat(Int(sender.value.rounded()))
        editorChipFontLabel?.text = "\(Int(edChipFont))"
    }

    private func refillEditorPreview() {
        guard let preview = editorPreview else { return }
        for arranged in preview.arrangedSubviews {
            preview.removeArrangedSubview(arranged)
            arranged.removeFromSuperview()
        }
        preview.spacing = edGap
        for c in preview.constraints where c.firstAttribute == .height { c.constant = edH }
        for ch in ["Q", "W", "E", "R", "T", "Y"] {
            let b = UIButton(type: .system)
            b.setTitle(ch, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: edFont, weight: .medium)
            b.setTitleColor(.label, for: .normal)
            b.backgroundColor = keyColor
            b.layer.cornerRadius = 12
            b.layer.borderWidth = edBorders ? 1 : 0
            b.layer.borderColor = UIColor.black.withAlphaComponent(0.55).cgColor
            b.isEnabled = false
            preview.addArrangedSubview(b)
        }
    }

    @objc private func edTogglePrudent() { edPrudent.toggle(); buildKeyboard() }
    @objc private func edTogglePopup() { edPopup.toggle(); buildKeyboard() }
    @objc private func edToggleSugg() { edSugg.toggle(); buildKeyboard() }
    @objc private func edToggleBorders() { edBorders.toggle(); buildKeyboard() }
    @objc private func edToggleEnter() { edEnter.toggle(); buildKeyboard() }
    private func dismissLabel(_ m: Int) -> String {
        m == 1 ? "Button" : m == 2 ? "Both" : m == 3 ? "Off" : "Flick"
    }
    @objc private func edCycleDismiss() { edDismiss = (edDismiss + 1) % 4; buildKeyboard() }

    @objc private func edHeightChanged(_ sender: UISlider) {
        edH = CGFloat(Int(sender.value.rounded()))
        editorHLabel?.text = "\(Int(edH))"
        refillEditorPreview()
    }

    @objc private func edGapChanged(_ sender: UISlider) {
        edGap = CGFloat(Int(sender.value.rounded()))
        editorGapLabel?.text = "\(Int(edGap))"
        refillEditorPreview()
    }

    @objc private func editorCloseTapped() {
        editorOpen = false
        buildKeyboard()
        hideVariants()
    }

    @objc private func editorWordsTapped() {
        editorOpen = false
        wordsOpen = true
        wordsPage = 0
        buildKeyboard()
    }

    @objc private func editorDoneTapped() {
        prudentEnabled = edPrudent; popupEnabled = edPopup
        suggEnabled = edSugg
        keyRowH = edH; keyGap = edGap; bordersOn = edBorders
        keyFont = edFont; themeName = edTheme; spaceHaptic = edHaptic
        chipFont = edChipFont
        enterKeyOn = edEnter
        dismissMode = edDismiss
        lang = edLang
        wordStore.set(edLang, forKey: langKey)
        UserDefaults.standard.set(edLang, forKey: langKey)
        for c in chips { c.titleLabel?.font = .systemFont(ofSize: chipFont, weight: .medium) }
        wordStore.set(edDismiss, forKey: dismissKey)
        UserDefaults.standard.set(edDismiss, forKey: dismissKey)
        // Saved in BOTH of the keyboard's own stores, like the language
        // flip: the keyboard always reads its own last word (v0.11).
        for (key, val) in [(prudentKey, edPrudent), (popupKey, edPopup),
                           (suggKey, edSugg),
                           (bordersKey, edBorders),
                           (enterKeyKey, edEnter)] {
            wordStore.set(val, forKey: key)
            UserDefaults.standard.set(val, forKey: key)
        }
        wordStore.set(Int(edH), forKey: keyHKey)
        UserDefaults.standard.set(Int(edH), forKey: keyHKey)
        wordStore.set(Int(edGap), forKey: keyGapKey)
        UserDefaults.standard.set(Int(edGap), forKey: keyGapKey)
        wordStore.set(Int(edFont), forKey: fontKey)
        UserDefaults.standard.set(Int(edFont), forKey: fontKey)
        wordStore.set(edTheme, forKey: themeKey)
        UserDefaults.standard.set(edTheme, forKey: themeKey)
        wordStore.set(edHaptic, forKey: hapticKey)
        UserDefaults.standard.set(edHaptic, forKey: hapticKey)
        wordStore.set(Int(edChipFont), forKey: chipFontKey)
        UserDefaults.standard.set(Int(edChipFont), forKey: chipFontKey)
        applyAppAppearance()   // v0.18: a new theme takes effect at once
        applyTrayColor()
        if !popupEnabled { hidePopup() }
        if logEnabled { logEvent(k: "CFG", m: "editor-done", viewPoint: .zero, frame: nil) }
        editorOpen = false
        pageCache.removeAll()   // v0.15: geometry/settings changed
        suppressNextCacheSave = true   // v0.22: don't re-save the stale page
        buildKeyboard()
        hideVariants()
        flashBar("Editor applied \u{2713}", "")
    }


    // MARK: - v0.12 Words editor (Brian)

    private func sortedPersonal() -> [String] {
        personal.sorted {
            let c0 = learned[$0] ?? 0, c1 = learned[$1] ?? 0
            return c0 != c1 ? c0 > c1 : $0 < $1
        }
    }

    // MARK: - v0.58i: the correction diary (diagnostics)
    //
    // Brian's design (2026-12-05; spec:
    // corrector-lab/diagnostics_design.md): deep corrector
    // testing needs REAL tap data — pasted text is a bad
    // measurement because he corrects before sending and
    // the tap stream is lost. The diary records WORDS,
    // never sentences: the typed form of one completed
    // word and what the corrector did to it (the single
    // exception is a pair event, whose two words ARE the
    // corrected unit). Local only, in the keyboard's own
    // store; nothing leaves the device except when Brian
    // taps Copy Diary and pastes the result himself. The
    // diary is OBSERVATION ONLY — it never feeds a score,
    // a guard or a decision.

    /// What a completion was, for the diary's line
    /// alphabet (spec §2.3): = none, F fix (with its
    /// channel), X split, J join, M pair-memory fire,
    /// C his own hand correction from the bar.
    private enum DiaryKind {
        case none, fix(FixChannel), split, join, memory, chip
    }

    private let diaryKey = "bk_diary_v1"        // [String] — pre-formatted export lines
    private let diaryAggKey = "bk_diaryagg_v1"   // [String: [String: Int]] — per-session aggregates
    private let diaryMetaKey = "bk_diarymeta_v1" // Int — the next session id
    private lazy var diaryLines: [String] = wordStore.stringArray(forKey: diaryKey) ?? []
    private lazy var diaryAgg: [String: [String: Int]] =
        wordStore.dictionary(forKey: diaryAggKey) as? [String: [String: Int]] ?? [:]

    private var diaryStampFormatter: DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f
    }
    private func diaryStamp(_ d: Date) -> String { diaryStampFormatter.string(from: d) }

    /// A form as the diary writes it: a space inside a
    /// form is written "+" (a pair event's two words are
    /// one payload). The formatter owns the encoding, so
    /// no caller ever pre-encodes.
    private func diaryForm(_ s: String) -> String {
        s.replacingOccurrences(of: " ", with: "+")
    }

    private func diaryLine(typed: String, final: String, kind: DiaryKind) -> String {
        switch kind {
        case .none: return "= \(diaryForm(typed))"
        case .fix(let ch): return "F \(diaryForm(typed))>\(diaryForm(final)):\(ch.code)"
        case .split: return "X \(diaryForm(typed))>\(diaryForm(final))"
        case .join: return "J \(diaryForm(typed))>\(diaryForm(final))"
        case .memory: return "M \(diaryForm(typed))>\(diaryForm(final))"
        case .chip: return "C \(diaryForm(typed))>\(diaryForm(final))"
        }
    }

    /// v0.72i (LABLOG entry #43): a pattern-7 retro
    /// fire's diary line — an F:PT pair-style event
    /// belonging to the PREVIOUS word, written
    /// before the current completion's own line.
    private func diaryRetroLine(typed: String, final: String) {
        diaryRetroLine(typed: typed, final: final, kind: .fix(.pt))
    }

    /// v0.77i (LABLOG entries #51-#53): the retro
    /// line with its channel named — pattern 9's
    /// JOIN writes the J channel, the lock-yield
    /// and TF-early retros their ED/TF channels.
    private func diaryRetroLine(typed: String, final: String, kind: DiaryKind) {
        diaryRollIfNeeded(now: Date())
        diaryLines.append(diaryLine(typed: typed, final: final, kind: kind))
        diaryBump("f")
        diaryPersist()
    }

    /// v0.72i (LABLOG entry #45): the opening-mark
    /// event — Q on insert, U on undo, carrying
    /// mark + placement class and never sentence
    /// text (the diary's words-only discipline).
    private func diaryMarkLine(mark: String, placementClass: String, undo: Bool) {
        diaryRollIfNeeded(now: Date())
        diaryLines.append("\(undo ? "U" : "Q") \(mark):\(placementClass)")
        diaryBump(undo ? "u" : "f")
        diaryPersist()
    }

    /// Session roll (spec §2.5): a new session when the
    /// diary has none or the last completion is over
    /// 120 s old. Creates the aggregate entry, caps the
    /// aggregates at the newest 20 sessions, and appends
    /// the session header line to the diary itself.
    private func diaryRollIfNeeded(now: Date) {
        if diarySessionID != 0, let last = diaryLastAt,
           now.timeIntervalSince(last) <= 120 { return }
        let next = wordStore.integer(forKey: diaryMetaKey) + 1
        wordStore.set(next, forKey: diaryMetaKey)
        diarySessionID = next
        diaryAgg["\(next)"] = ["w": 0, "f": 0, "u": 0, "s": 0, "t": 0,
                               "t0": Int(now.timeIntervalSince1970 / 60)]
        let ids = diaryAgg.keys.compactMap { Int($0) }.sorted()
        if ids.count > 20 {
            for id in ids.prefix(ids.count - 20) { diaryAgg.removeValue(forKey: "\(id)") }
        }
        diaryLines.append("## S\(next) · \(diaryStamp(now)) · \(appVersionShort)")
    }

    /// FIFO rotation (cap 2,000 lines) + persistence of
    /// BOTH stores (spec §2.2). v0.79i: the write
    /// leaves the touch path — rotation stays on main,
    /// the snapshot writes on the store queue, at most
    /// every 2 s while typing; flushDiaryNow forces
    /// it (viewWillDisappear, 📋 Data copy).
    private var diaryDirty = false
    private var lastDiaryFlush = Date.distantPast
    private func diaryPersist() {
        while diaryLines.count > 2000 { diaryLines.removeFirst() }
        diaryDirty = true
        if Date().timeIntervalSince(lastDiaryFlush) > 2 { flushDiaryNow() }
    }

    private func flushDiaryNow() {
        guard diaryDirty else { return }
        diaryDirty = false
        lastDiaryFlush = Date()
        let linesSnap = diaryLines, aggSnap = diaryAgg
        let store = wordStore, dk = diaryKey, ak = diaryAggKey
        storeQueue.async {
            store.set(linesSnap, forKey: dk)
            store.set(aggSnap, forKey: ak)
        }
    }

    private func diaryBump(_ key: String) {
        guard diarySessionID != 0 else { return }
        var agg = diaryAgg["\(diarySessionID)"]
            ?? ["w": 0, "f": 0, "u": 0, "s": 0, "t": 0, "t0": 0]
        agg[key, default: 0] += 1
        diaryAgg["\(diarySessionID)"] = agg
    }

    /// THE recording entry for a completed word (spec
    /// §2.4): rolls the session, accumulates active
    /// typing seconds (gaps of 0 < gap ≤ 5 s between
    /// completions of the SAME session; longer gaps are
    /// thinking, not typing), appends the line, updates
    /// the aggregates, rotates and persists.
    private func diaryComplete(typed: String, final: String, kind: DiaryKind) {
        let now = Date()
        let sameSession = diarySessionID != 0 && diaryLastAt != nil
            && now.timeIntervalSince(diaryLastAt!) <= 120
        diaryRollIfNeeded(now: now)
        if sameSession, let last = diaryLastAt {
            let gap = now.timeIntervalSince(last)
            if gap > 0 && gap <= 5 {
                var agg = diaryAgg["\(diarySessionID)"]
                    ?? ["w": 0, "f": 0, "u": 0, "s": 0, "t": 0, "t0": 0]
                agg["t", default: 0] += Int(gap.rounded())
                diaryAgg["\(diarySessionID)"] = agg
            }
        }
        diaryLastAt = now
        diaryLines.append(diaryLine(typed: typed, final: final, kind: kind))
        diaryBump("w")
        switch kind {
        case .none, .chip: break   // words +1, fixes +0
        case .fix(_), .split, .join, .memory: diaryBump("f")
        }
        diaryPersist()
    }

    /// Standalone diary acts (spec §2.4 H3–H6): an undo
    /// (U), a deliberate save (S), a tap-word keep (K),
    /// a chip correction (C). They never pace the typing
    /// clock — only completions touch diaryLastAt.
    private func diaryAct(_ line: String, undo: Bool = false, save: Bool = false) {
        diaryRollIfNeeded(now: Date())
        diaryLines.append(line)
        if undo { diaryBump("u") }
        if save { diaryBump("s") }
        diaryPersist()
    }

    /// Spec §1.2: My Words, verbatim, one per line, in
    /// the editor's own order, under a one-line header.
    /// An empty list copies just the header.
    @objc private func wordsCopyTapped() {
        let words = allPersonalWords()
        let header = "# MyKeys words · \(versionMarker) · \(diaryStamp(Date())) · \(words.count) words"
        UIPasteboard.general.string = ([header] + words).joined(separator: "\n")
        flashBar("✓ Words copied", "\(personal.count) words")
    }

    private func diaryHeaderID(_ line: String) -> Int? {
        // "## S12 · 2026-12-06 09:02 · v0.58i" → 12
        guard line.hasPrefix("## S") else { return nil }
        return Int(String(line.dropFirst(4).prefix { $0.isNumber }))
    }

    private func diaryHeaderStamp(_ line: String) -> String {
        // "## S12 · 2026-12-06 09:02 · v0.58i" → the stamp
        let parts = line.components(separatedBy: " · ")
        return parts.count >= 2 ? parts[1] : ""
    }

    /// Spec §3: the diary export. Lines group under
    /// their session headers; each group with a surviving
    /// aggregate gets its speed block (computed here,
    /// never stored, so it can't drift from the
    /// counters); orphan lines (rotation ate a header)
    /// export under one S? group, with the speed block
    /// too when exactly one aggregate is unattributed.
    ///
    /// v0.62i (Brian): ONE 📋 Data button copies the diary
    /// AND the taps together — they always travel as a
    /// pair, so they copy as a pair: one combined header
    /// line, then the diary export exactly as before, then
    /// the taps export exactly as v0.61i (each keeps its
    /// own header and session headers, so the two blocks
    /// stay parseable and session-aligned).
    @objc private func dataCopyTapped() {
        flushLog()
        flushDiaryNow()   // v0.79i: stores current before the copy
        var groups: [(id: Int?, header: String?, lines: [String])] = []
        for line in diaryLines {
            if let id = diaryHeaderID(line) {
                groups.append((id, line, []))
            } else if groups.isEmpty {
                groups.append((nil, nil, [line]))
            } else {
                groups[groups.count - 1].lines.append(line)
            }
        }
        func speedBlock(_ agg: [String: Int]) -> String {
            let w = agg["w"] ?? 0, f = agg["f"] ?? 0, u = agg["u"] ?? 0
            let s = agg["s"] ?? 0, t = agg["t"] ?? 0
            let wpm = t > 0 ? Double(w) / (Double(t) / 60.0) : 0
            return "W \(w) F \(f) U \(u) S \(s) T \(t) WPM \(String(format: "%.1f", wpm))"
        }
        let headerIDs = Set(groups.compactMap { $0.id })
        let unattributed = diaryAgg.keys.compactMap { Int($0) }
            .filter { !headerIDs.contains($0) }.sorted()
        var out: [String] = []
        var totalW = 0, totalF = 0, totalU = 0, totalS = 0
        var firstStart: String? = nil, lastStart: String? = nil
        var sessionCount = 0
        for g in groups {
            if let header = g.header, let id = g.id {
                sessionCount += 1
                out.append(header)
                out.append(contentsOf: g.lines)
                if let agg = diaryAgg["\(id)"] {
                    out.append(speedBlock(agg))
                    totalW += agg["w"] ?? 0; totalF += agg["f"] ?? 0
                    totalU += agg["u"] ?? 0; totalS += agg["s"] ?? 0
                }
                let stamp = diaryHeaderStamp(header)
                if firstStart == nil { firstStart = stamp }
                lastStart = stamp
            } else {
                out.append("## S? · (inicio rotado)")
                out.append(contentsOf: g.lines)
                if unattributed.count == 1, let agg = diaryAgg["\(unattributed[0])"] {
                    out.append(speedBlock(agg))
                    totalW += agg["w"] ?? 0; totalF += agg["f"] ?? 0
                    totalU += agg["u"] ?? 0; totalS += agg["s"] ?? 0
                }
            }
        }
        let headerLine: String
        if groups.isEmpty {
            headerLine = "# MyKeys diary · \(versionMarker) · sin registros · 0 sessions · 0 words · 0 fixes · 0 undos · 0 saves"
        } else {
            headerLine = "# MyKeys diary · \(versionMarker) · \(firstStart ?? "—")→\(lastStart ?? "—") · \(sessionCount) sessions · \(totalW) words · \(totalF) fixes · \(totalU) undos · \(totalS) saves"
        }
        let diaryText = ([headerLine] + out).joined(separator: "\n")

        // The taps export, exactly as v0.61i built it (its
        // own header and ## T<n> session headers included):
        // the recording's raw JSON lines, grouped under
        // session headers split by the SAME 120 s gap rule
        // the diary uses, so a taps block and a diary block
        // align session by session.
        func epochMs(_ line: String) -> Int? {
            guard let r = line.range(of: "\"t\":") else { return nil }
            let digits = line[r.upperBound...].prefix { $0.isNumber }
            return Int(String(digits))
        }
        var tapsOut: [String] = []
        var tapsSessions = 0
        var prevMs: Int? = nil
        var tapsFirst: String? = nil, tapsLast: String? = nil
        for line in tapsLines {
            if let ms = epochMs(line) {
                if prevMs == nil || ms - prevMs! > 120_000 {
                    tapsSessions += 1
                    let stamp = diaryStamp(Date(timeIntervalSince1970: Double(ms) / 1000.0))
                    tapsOut.append("## T\(tapsSessions) · \(stamp) · \(appVersionShort)")
                    if tapsFirst == nil { tapsFirst = stamp }
                    tapsLast = stamp
                }
                prevMs = ms
            }
            tapsOut.append(line)
        }
        let tapsHeaderLine: String
        if tapsLines.isEmpty {
            tapsHeaderLine = "# MyKeys taps · \(versionMarker) · sin registros · 0 sessions · 0 taps"
        } else {
            tapsHeaderLine = "# MyKeys taps · \(versionMarker) · \(tapsFirst ?? "—")→\(tapsLast ?? "—") · \(tapsSessions) sessions · \(tapsLines.count) taps"
        }
        let tapsText = ([tapsHeaderLine] + tapsOut).joined(separator: "\n")

        let dataHeader = "# MyKeys data · \(versionMarker) · \(diaryStamp(Date()))"
        UIPasteboard.general.string = [dataHeader, diaryText, tapsText].joined(separator: "\n")
        flashBar("✓ Data copied", "\(totalW) words · \(tapsLines.count) taps")
    }

    /// Spec §3.4: clearing is his hand only — copying
    /// NEVER auto-clears, so a lost paste is re-copyable.
    /// The session-id counter keeps rising across clears
    /// (ids never repeat).
    /// v0.62i (Brian): 🗑 Data is the diagnostics family's
    /// SINGLE clear — it wipes the diary stores AND the
    /// taps store (the log panel's Erase is gone, so this
    /// is now the recording's only clear too).
    @objc private func dataClearTapped() {
        diaryLines = []
        diaryAgg = [:]
        diarySessionID = 0
        diaryLastAt = nil
        diaryDirty = false
        tapsLines = []
        logCount = 0
        tapsDirty = 0
        // v0.79i: the clear writes through the store
        // queue, serially after any queued snapshot,
        // so no stale write can resurrect the data.
        let store = wordStore
        let dk = diaryKey, ak = diaryAggKey, tk = tapsKey
        storeQueue.async {
            store.set([String](), forKey: dk)
            store.set([String: [String: Int]](), forKey: ak)
            store.set([String](), forKey: tk)
        }
        flashBar("🗑 Data cleared", "")
    }

    private func buildWordsEditor() {
        let head = editorRow(38)
        let title = editorLabel("📖 My words")
        title.font = .systemFont(ofSize: 17, weight: .bold)
        head.addArrangedSubview(title)
        let close = UIButton(type: .system)
        close.setTitle("✕", for: .normal)
        close.titleLabel?.font = .systemFont(ofSize: 18, weight: .bold)
        close.setTitleColor(.label, for: .normal)
        close.backgroundColor = .tertiarySystemBackground
        close.layer.cornerRadius = 8
        close.widthAnchor.constraint(equalToConstant: 44).isActive = true
        close.addTarget(self, action: #selector(wordsCloseTapped), for: .touchUpInside)
        head.addArrangedSubview(close)

        let sub = editorRow(24)
        let hint = editorLabel("Tap a word to delete it", size: 13)
        hint.textColor = .secondaryLabel
        sub.addArrangedSubview(hint)

        // 6 rows x 3 = 18 of HIS words per page — he asked for double
        // height, so this page is much taller than the letters page.
        // v0.16 (Brian): ALL his words — pinned first, then everything
        // the keyboard has learned, by frequency — so he can SEE the
        // learning (v0.12 showed only the pinned ones and he rightly
        // concluded nothing was being learned).
        let words = allPersonalWords()
        let perPage = 18
        let pages = max(1, (words.count + perPage - 1) / perPage)
        wordsPage = min(wordsPage, pages - 1)
        let slice = Array(words.dropFirst(wordsPage * perPage).prefix(perPage))
        for r in 0..<6 {
            let row = editorRow(46)
            row.distribution = .fillEqually
            for c in 0..<3 {
                let idx = r * 3 + c
                let b = UIButton(type: .system)
                if idx < slice.count {
                    b.setTitle(slice[idx], for: .normal)
                    b.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
                    b.setTitleColor(keyTitleColor, for: .normal)
                    b.backgroundColor = keyColor
                    b.layer.cornerRadius = 8
                    if bordersOn { outline(b) }
                    b.accessibilityIdentifier = slice[idx]
                    b.addTarget(self, action: #selector(wordChipDeleteTapped(_:)), for: .touchUpInside)
                } else {
                    b.backgroundColor = .clear
                    b.isEnabled = false
                }
                row.addArrangedSubview(b)
            }
        }

        let pager = editorRow(40)
        pager.distribution = .fillEqually
        pager.addArrangedSubview(stripButton("⬅", #selector(wordsPrevTapped)))
        let pageLabel = editorLabel("Page \(wordsPage + 1)/\(pages)", size: 14)
        pageLabel.textAlignment = .center
        pager.addArrangedSubview(pageLabel)
        pager.addArrangedSubview(stripButton("➡", #selector(wordsNextTapped)))

        let actions = editorRow(44)
        actions.distribution = .fillEqually
        let add = UIButton(type: .system)
        add.setTitle("＋ Add", for: .normal)
        add.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        add.setTitleColor(.label, for: .normal)
        add.backgroundColor = keyColor
        add.layer.cornerRadius = 8
        add.addTarget(self, action: #selector(wordsAddTapped), for: .touchUpInside)
        actions.addArrangedSubview(add)
        let wipe = UIButton(type: .system)
        wipe.setTitle("🗑 Learned", for: .normal)
        wipe.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        wipe.setTitleColor(.label, for: .normal)
        wipe.backgroundColor = keyColor
        wipe.layer.cornerRadius = 8
        wipe.addTarget(self, action: #selector(wordsWipeLearnedTapped), for: .touchUpInside)
        actions.addArrangedSubview(wipe)

        // v0.58i (diagnostics, spec §1.1): the copy row,
        // directly under the actions row, same construction
        // as the Add button. His words and his diary leave
        // the device only when HE taps one of these.
        // v0.61i: a fourth button, 📋 Taps — the recording
        // leaves the same way.
        // v0.62i (Brian): 📋 Diary + 📋 Taps merge into ONE
        // 📋 Data (they always travel together), and
        // 🗑 Data clears both stores — the log panel's
        // Erase is deleted, so this row is the diagnostics
        // family's whole interface. Three buttons now.
        func diaryButton(_ title: String, _ action: Selector) -> UIButton {
            let b = UIButton(type: .system)
            b.setTitle(title, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
            b.titleLabel?.adjustsFontSizeToFitWidth = true   // three across since v0.62i
            b.titleLabel?.minimumScaleFactor = 0.6
            b.setTitleColor(.label, for: .normal)
            b.backgroundColor = keyColor
            b.layer.cornerRadius = 8
            b.addTarget(self, action: action, for: .touchUpInside)
            return b
        }
        let diaryRow = editorRow(44)
        diaryRow.distribution = .fillEqually
        diaryRow.addArrangedSubview(diaryButton("📋 Words", #selector(wordsCopyTapped)))
        diaryRow.addArrangedSubview(diaryButton("📋 Data", #selector(dataCopyTapped)))
        diaryRow.addArrangedSubview(diaryButton("🗑 Data", #selector(dataClearTapped)))

        let doneRow = editorRow(44)
        let done = UIButton(type: .system)
        done.setTitle("\u{2713} Done", for: .normal)
        done.titleLabel?.font = .systemFont(ofSize: 15, weight: .bold)
        done.setTitleColor(.white, for: .normal)
        done.backgroundColor = .systemTeal
        done.layer.cornerRadius = 8
        done.addTarget(self, action: #selector(wordsCloseTapped), for: .touchUpInside)
        doneRow.addArrangedSubview(done)

        heightConstraint.constant = kbBaseHeight + 270 + 49   // v0.58i: +49 for the diary row
    }

    @objc private func wordsCloseTapped() {
        wordsOpen = false
        buildKeyboard()
        hideVariants()
    }

    @objc private func wordChipDeleteTapped(_ sender: UIButton) {
        guard let w = sender.accessibilityIdentifier else { return }
        personal.remove(w)
        wordStore.set(Array(personal), forKey: personalKey)
        // v0.16: the editor now lists learned words too — deleting one
        // must kill it in BOTH drawers or it would rise from the dead.
        learned[w] = nil
        learnedFolded[w] = nil
        wordStore.set(learned, forKey: learnedKey)
        if logEnabled { logEvent(k: "CFG", m: "word-del", viewPoint: .zero, frame: nil) }
        buildKeyboard()
    }

    @objc private func wordsWipeLearnedTapped() {
        learned = [:]
        learnedFolded = [:]
        bigrams = [:]
        lastCompletedWord = nil
        wordStore.set(learned, forKey: learnedKey)
        wordStore.set(bigrams, forKey: bigramKey)
        if logEnabled { logEvent(k: "CFG", m: "wipe-learned", viewPoint: .zero, frame: nil) }
        buildKeyboard()
        flashBar("Learned words cleared", "")
    }

    @objc private func wordsAddTapped() {
        wordsOpen = false
        addingWord = true
        buildKeyboard()
        showAddWordStrip()
        flashBar("Type the new word", "")
    }

    private func showAddWordStrip() {
        for v in variantStrip.arrangedSubviews {
            variantStrip.removeArrangedSubview(v)
            v.removeFromSuperview()
        }
        variantStrip.addArrangedSubview(stripButton("📌 Save word", #selector(addWordSaveTapped)))
        variantStrip.addArrangedSubview(stripButton("✕ Cancel", #selector(addWordCancelTapped)))
        variantStrip.isHidden = false
        panelStrip?.isHidden = true
        heightConstraint.constant = kbBaseHeight + 47
    }

    @objc private func addWordSaveTapped() {
        let w = localWord
        guard w.count >= 2 else {
            flashBar("Type the word first", "")
            return
        }
        personal.insert(w)
        wordStore.set(Array(personal), forKey: personalKey)
        // v0.58i (diagnostics, spec §2.4 H5b): a deliberate
        // save in the editor is an S act in the diary.
        diaryAct("S \(w)", save: true)
        for _ in w { textDocumentProxy.deleteBackward() }
        localWord = ""
        if logEnabled { logEvent(k: "CFG", m: "word-add", viewPoint: .zero, frame: nil) }
        hideVariants()
        // Back into the words editor so he sees the save landed.
        wordsOpen = true
        wordsPage = max(0, (personal.count - 1) / 18)
        buildKeyboard()
        flashBar("Saved: \(w)", "")
    }

    @objc private func addWordCancelTapped() {
        hideVariants()
        wordsOpen = true
        buildKeyboard()
    }

    // v0.61i: logToggleTapped is GONE — recording is always on,
    // there is nothing to toggle.
    // v0.62i: logCopyTapped / logClearTapped are GONE too —
    // Brian deleted the panel's Copy/Erase pair; the data
    // leaves and clears only through the Words editor's
    // 📋 Data / 🗑 Data.

    /// Show a two-part message in the suggestion bar for ~1.4s.
    private func flashBar(_ a: String, _ b: String) {
        chips[0].setTitle(a, for: .normal)
        chips[1].setTitle(b, for: .normal)
        chips[2].setTitle("", for: .normal)
        for c in chips { c.isEnabled = false; c.alpha = 1 }
        NSObject.cancelPreviousPerformRequests(withTarget: self,
                                               selector: #selector(refreshBar),
                                               object: nil)
        perform(#selector(refreshBar), with: nil, afterDelay: 1.4)
    }

    // MARK: - Proximity rescue (V1.7)
    //
    // Buttons only hear touches that BEGIN on them. A wide thumb landing
    // in the 6pt gap between keys began on NO button, and the whole touch
    // was lost — the likely source of the dropped letters that survived
    // touch-down commit. Touches that begin on a non-button view bubble
    // up the responder chain to here; we assign them to the nearest
    // TYPING key (typingKeys — function keys are not in that list, so a
    // rescued touch can never delete or hit return). v0.59i: the rescue
    // assigns the touch-down only — a rescued touch that then drags
    // types nothing more (slide typing is gone).

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesBegan(touches, with: event)
        for touch in touches {
            if touch.view is UIButton { continue }   // buttons handle themselves
            let p = touch.location(in: nil)
            // Never rescue from the suggestion bar or the variants strip:
            // a brush across them must not rain letters from the top row.
            if suggestionBar != nil, suggestionBar.window != nil,
               suggestionBar.convert(suggestionBar.bounds, to: nil).contains(p) { continue }
            if variantStrip != nil, !variantStrip.isHidden, variantStrip.window != nil,
               variantStrip.convert(variantStrip.bounds, to: nil).contains(p) { continue }
            guard let key = nearestTypingKey(to: p) else {
                // A gap touch no typing key claimed: log the miss (only
                // below the suggestion bar — brushes on the bar are noise).
                if logEnabled, p.y > suggestionBar.convert(suggestionBar.bounds, to: nil).maxY {
                    logEvent(k: "∅", m: "miss", viewPoint: view.convert(p, from: nil), frame: nil)
                }
                continue
            }
            rescueCommit(key, windowPoint: p)
        }
    }

    /// A key whose slightly-expanded frame holds the point
    /// wins; otherwise the nearest key centre within 36pt.
    private func nearestTypingKey(to p: CGPoint) -> KeyButton? {
        var best: KeyButton?
        var bestDist = CGFloat.greatestFiniteMagnitude
        for key in typingKeys where key.window != nil {
            let f = KeyButton.frameCache[ObjectIdentifier(key)] ?? key.convert(key.bounds, to: nil)
            if f.insetBy(dx: -5, dy: -3).contains(p) {
                let d = hypot(f.midX - p.x, f.midY - p.y)
                if d < bestDist { bestDist = d; best = key }
            }
        }
        if best != nil { return best }
        for key in typingKeys where key.window != nil {
            let f = KeyButton.frameCache[ObjectIdentifier(key)] ?? key.convert(key.bounds, to: nil)
            let d = hypot(f.midX - p.x, f.midY - p.y)
            if d < bestDist { bestDist = d; best = key }
        }
        return bestDist <= 36 ? best : nil
    }

    // MARK: - Actions

    private func insertTextSmart(_ text: String) {
        // v0.51i: every letter keystroke funnels through
        // here — a keystroke drops the tap-word trigger (T1).
        tapCursorMoved = false
        // v0.35i: while the emoji search is open, keys feed the
        // search box, not the document.
        if emojiSearchOn {
            emojiQuery += text
            updateSuggestions()
            return
        }
        if text.count == 1, let c = text.first, !c.isLetter, c != " " {
            // v0.72i (LABLOG entry #45): a punctuation
            // keystroke clears any mark undo offer
            // (the ? or ! below may set a fresh one).
            pendingMarkUndo = nil
            // v0.72i (LABLOG entry #43): the completion
            // kind rides into the judge — pattern 7's
            // comma gate reads it.
            completeWord(punct: c)   // a punctuation mark completes a word
            localWord = ""
            // v0.16 (Brian): punctuation hugs the word. "palabra" + space
            // + "!" used to stay "palabra !" — eat the space so it lands
            // as "palabra!". Only after a letter, so "3 ," and emoji are
            // untouched.
            if ".,;:!?".contains(c) {
                let before = textDocumentProxy.documentContextBeforeInput ?? ""
                if before.hasSuffix(" "),
                   let prev = before.dropLast().last, prev.isLetter {
                    textDocumentProxy.deleteBackward()
                }
            }
        }
        lastSpaceAt = nil   // any real character breaks a double-space chain
        var out = text
        if text.count == 1, text.first!.isLetter {
            out = (shift == .off) ? text.lowercased() : text.uppercased()
        }
        textDocumentProxy.insertText(out)
        // v0.72i (LABLOG entry #45): the closing mark
        // is the meaning signal — mechanism (a)
        // retro-inserts the opening mark now, after
        // the completion and the hug have landed.
        if out == "?" || out == "!" {
            retroInsertOpeningMark(closing: out.first!)
        }
        if out.count == 1, let oc = out.first, oc.isLetter { localWord.append(oc); pendingUndo = nil; pendingPairKey = nil; pendingPatternFrame = nil; pendingMarkUndo = nil }
        if text.count == 1, text.first!.isLetter {
            // v0.70i (LABLOG entry #40): a typed letter
            // consumes the one-shot arm and clears both
            // manual latches, then the display re-derives
            // (the context now ends with the letter, so
            // it derives off; caps lock is untouched).
            // Visuals update in place via setShift —
            // never rebuild mid-typing.
            manualOnce = false
            manualOff = false
            recomputeShift()
        }
        updateSuggestions()
    }

    /// Shift visuals WITHOUT rebuilding the keyboard. V1.2 rebuilt the
    /// whole view on every shift change and auto-shift check, and those
    /// rebuilds swallowed touches while Brian typed fast.
    private func applyShiftVisuals() {
        // v0.29i flash hypothesis (Brian reopened it 2026-11-23):
        // the keys are .system UIButtons, and a system button
        // ANIMATES every title change (fade out / fade in). 26
        // letters crossfading at once reads as a white flash.
        // Page swaps never flashed because buildKeyboard() runs
        // inside performWithoutAnimation — the shift retitle path
        // never got that treatment. Standard documented cure:
        // retitle inside performWithoutAnimation + layoutIfNeeded.
        UIView.performWithoutAnimation {
            for b in letterButtons {
                guard let base = b.accessibilityLabel else { continue }
                b.setTitle(shift == .off ? base : base.uppercased(), for: .normal)
                b.layoutIfNeeded()
            }
            shiftButton?.setTitle(shift == .off ? "⇧" : "⇪", for: .normal)
            if let sb = shiftButton {
                if shift == .off { paint(sb, normal: functionKeyColor, pressed: functionPressedColor) }
                else { paint(sb, normal: .systemOrange, pressed: .systemOrange) }
                sb.layoutIfNeeded()
            }
        }
    }

    @objc private func letterTouchedDown(_ sender: KeyButton) {
        guard let label = sender.accessibilityLabel ?? sender.title(for: .normal) else { return }
        if emojiSearchOn {
            emojiQuery += label
            updateSuggestions()
            return
        }
        insertTextSmart(label)
        pendingVariantKey = sender   // a long-press variant may replace this char
        pendingBaseChar = localWord.last.map { String($0) }
        showPopup(for: sender)
    }

    /// A rescued gap touch (V1.7) was assigned this key — type
    /// it as if tapped. Only typing keys are ever passed here.
    /// v0.59i: this is slideCommit's surviving core — its drag
    /// paths (slide-letters mode and the glide branch) are
    /// deleted; the proximity rescue is a TAP feature, so it
    /// stays, always on, with no setting.
    private func rescueCommit(_ target: KeyButton, windowPoint: CGPoint) {
        guard variantStrip == nil || variantStrip.isHidden else { return }
        if logEnabled {
            logEvent(k: keyLabel(target), m: "rescue",
                     viewPoint: view.convert(windowPoint, from: nil),
                     frame: target.convert(target.bounds, to: view))
        }
        keyTouchedDown(target)   // the target family's own haptic
        if target.isSpaceKey {
            spaceTapped()
        } else if let label = target.accessibilityLabel ?? target.title(for: .normal) {
            insertTextSmart(label)
            pendingVariantKey = target
            pendingBaseChar = localWord.last.map { String($0) }
            showPopup(for: target)
        }
    }

    /// The classic key popup: the letter, enlarged, above the key — visual
    /// proof the key registered. V1.7 diet: ONE reused label, no fade
    /// animation (an animation per keystroke was pure main-thread cost).
    private func showPopup(for key: KeyButton) {
        guard popupEnabled,
              let text = key.title(for: .normal) ?? key.accessibilityLabel,
              !text.isEmpty, text.count <= 2, key.window != nil else { return }
        let l: UILabel
        if let existing = popupLabel {
            l = existing
        } else {
            l = UILabel()
            l.font = .systemFont(ofSize: 30, weight: .medium)
            l.textAlignment = .center
            l.layer.cornerRadius = 8
            l.layer.borderWidth = 0.5
            l.layer.borderColor = UIColor.separator.cgColor
            l.layer.masksToBounds = true
            popupLabel = l
        }
        l.text = text
        l.backgroundColor = keyPressedColor
        l.alpha = 1
        let kf = key.convert(key.bounds, to: view)
        l.frame = CGRect(x: kf.midX - 23, y: kf.minY - 58, width: 46, height: 54)
        view.addSubview(l)
        NSObject.cancelPreviousPerformRequests(withTarget: self,
                                               selector: #selector(hidePopup),
                                               object: nil)
        perform(#selector(hidePopup), with: nil, afterDelay: 0.3)
    }

    @objc private func hidePopup() {
        popupLabel?.removeFromSuperview()
    }

    @objc private func spaceTapped() {
        tapCursorMoved = false   // v0.51i (T1)
        if emojiSearchOn {
            emojiQuery += " "
            updateSuggestions()
            return
        }
        pendingVariantKey = nil; pendingBaseChar = nil   // v0.4: word boundary
        completeWord(viaSpace: true)   // the word before this space is complete
        localWord = ""
        let now = Date()
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        // Double space → ". " (Brian, V1.6): two quick spaces after a word
        // become period + space, and auto-shift capitalises the next word.
        // (The learn call above is a no-op in this branch: the context
        // ends with the first space, so there is no current word.)
        if let last = lastSpaceAt, now.timeIntervalSince(last) < 0.4 {
            // v0.30i (Brian): count ALL trailing spaces — after a
            // chip tap there can be two (the chip's + his), and the
            // old check only looked past ONE space, so the period
            // never came. Eat them all, then ". ".
            let trailing = before.reversed().prefix(while: { $0 == " " }).count
            if trailing > 0, let prev = before.dropLast(trailing).last,
               prev.isLetter || prev.isNumber {
                for _ in 0..<trailing { textDocumentProxy.deleteBackward() }
                // v0.77i (LABLOG entry #53): the
                // sentence-end sweep re-judges the
                // deferred verdicts terminated
                // before the ". " lands.
                sentenceEndSweep(doubleSpace: true)
                textDocumentProxy.insertText(". ")
                lastSpaceAt = nil
                recomputeShift()
                updateSuggestions()
                return
            }
        }
        textDocumentProxy.insertText(" ")
        lastSpaceAt = now
        recomputeShift()
        updateSuggestions()
    }

    // MARK: - v0.69i: the return key learns the field's face
    //
    // Brian (2026-12-05): in apps that need a Search
    // action (Google Maps) MyKeys' Enter did nothing and
    // he had to leave for Apple's keyboard — the kind of
    // exit a user may never come back from. The full
    // findings live in the search-key research note in
    // hidden_files; the short version: UITextDocumentProxy
    // conforms to UITextInputTraits, so the host field's
    // returnKeyType was readable all along — MyKeys
    // simply never read it. The fixes, as ranked there:
    // (1) a real return key wearing the field's face
    // exists in action fields even with his Enter option
    // off (bottomRow); (2) the space flick acts as
    // return in action fields without demanding the
    // trailing-space conversion that silently swallowed
    // it; (3) an action return submits the text as
    // typed — no corrector stage rewrites the query.

    /// The action types: submitting is the field's whole
    /// point. (.default and .continue are not actions.)
    private func isActionReturnKeyType(_ t: UIReturnKeyType) -> Bool {
        switch t {
        case .search, .google, .yahoo, .go, .send, .done,
             .next, .join, .route, .emergencyCall:
            return true
        default:
            return false
        }
    }

    private func proxyFieldIsEmpty() -> Bool {
        (textDocumentProxy.documentContextBeforeInput ?? "").isEmpty
            && (textDocumentProxy.documentContextAfterInput ?? "").isEmpty
    }

    /// Re-read the host's return-key type (called from
    /// textDidChange — Apple's documented pattern). A
    /// CHANGE drops the page cache and rebuilds, the
    /// appearance-flip pattern, so it happens on focus
    /// moves, not per keystroke. The dim state (an
    /// auto-return field sitting empty) is refreshed on
    /// every call; it is paint only — the key stays live.
    private func refreshReturnKey() {
        let t = textDocumentProxy.returnKeyType ?? .default
        if t != fieldReturnKeyType {
            fieldReturnKeyType = t
            if mainStack != nil {
                pageCache.removeAll()   // cached pages wear the old face
                suppressNextCacheSave = true   // v0.22: don't re-save the stale page
                buildKeyboard()
            }
        }
        updateReturnKeyDim()
    }

    private func updateReturnKeyDim() {
        guard let btn = view.viewWithTag(returnKeyTag) else { return }
        let dim = isActionReturnKeyType(fieldReturnKeyType)
            && (textDocumentProxy.enablesReturnKeyAutomatically ?? false)
            && proxyFieldIsEmpty()
        btn.alpha = dim ? 0.4 : 1.0
    }

    /// The return key's face in an action field: the
    /// magnifier for the search family, the type's own
    /// word otherwise — the system keyboards' convention.
    private func styleReturnKey(_ b: KeyButton, for t: UIReturnKeyType) {
        func symbol(_ name: String, _ fallback: String) {
            if let sym = UIImage(systemName: name,
                                 withConfiguration: UIImage.SymbolConfiguration(pointSize: 24, weight: .medium)) {
                b.setTitle(nil, for: .normal)
                b.setImage(sym, for: .normal)
                b.tintColor = keyTitleColor
            } else {
                b.setTitle(fallback, for: .normal)
            }
        }
        switch t {
        case .search, .google, .yahoo: symbol("magnifyingglass", "Search")
        case .emergencyCall: symbol("phone.fill", "SOS")
        case .go: b.setTitle("Go", for: .normal)
        case .send: b.setTitle("Send", for: .normal)
        case .done: b.setTitle("Done", for: .normal)
        case .next: b.setTitle("Next", for: .normal)
        case .join: b.setTitle("Join", for: .normal)
        case .route: b.setTitle("Route", for: .normal)
        default: break
        }
        b.accessibilityLabel = "Return"
    }

    /// v0.5 (Brian): the downward flick on the space bar = Enter. The
    /// space was already committed on touch-down; convert it — but ONLY
    /// when the document really ends with that plain space. If the tap
    /// was the second half of a double-space, the text ends in ". " and
    /// the flick is ignored (no half-converted punctuation).
    @objc private func spaceFlickedToEnter() {
        // v0.69i: in an action field the flick IS the
        // return key, unconditionally (research fix 2):
        // the conversion guard below silently swallowed
        // the flick in fields whose reported context does
        // not end with the committed space — Google Maps
        // was Brian's case. A trailing space is eaten
        // only when it is really there: the one this very
        // touch committed. returnTapped takes its own
        // action branch from here.
        if isActionReturnKeyType(textDocumentProxy.returnKeyType ?? .default) {
            let ctx = textDocumentProxy.documentContextBeforeInput ?? ""
            if ctx.hasSuffix(" ") {
                textDocumentProxy.deleteBackward()
            }
            lastSpaceAt = nil
            if logEnabled {
                logEvent(k: "SPACE", m: "flick-enter", viewPoint: .zero, frame: nil)
            }
            returnTapped()
            return
        }
        let context = textDocumentProxy.documentContextBeforeInput ?? ""
        guard context.hasSuffix(" "), !context.hasSuffix(". ") else { return }
        textDocumentProxy.deleteBackward()
        lastSpaceAt = nil
        if logEnabled {
            logEvent(k: "SPACE", m: "flick-enter", viewPoint: .zero, frame: nil)
        }
        returnTapped()
    }

    /// v0.30i: the swipe-down handler (wired in viewDidLoad). Fires
    /// once per gesture: a long, mostly-vertical downward drag that
    /// started above the bottom row hides the keyboard.
    private var dismissStartY: CGFloat = 0
    /// v0.32i: the little hide button at the space bar's right
    /// (Editor -> Hide: Button or Both).
    @objc private func dismissButtonTapped() { dismissKeyboard() }

    @objc private func dismissPanMoved(_ g: UIPanGestureRecognizer) {
        if g.state == .began { dismissStartY = g.location(in: view).y }
        guard g.state == .changed, dismissMode == 0 || dismissMode == 2 else { return }
        let t = g.translation(in: view)
        let startedAboveBottomRow = dismissStartY < view.bounds.height - keyRowH - 8
        if startedAboveBottomRow && t.y > 80 && t.y > 2.2 * abs(t.x) {
            g.isEnabled = false
            g.isEnabled = true   // stop this gesture firing twice
            dismissKeyboard()   // UIInputViewController's own API — the extension-safe way
        }
    }

    @objc private func returnTapped() {
        tapCursorMoved = false   // v0.51i (T1)
        if emojiSearchOn { exitEmojiSearch(); return }   // v0.35i
        pendingVariantKey = nil; pendingBaseChar = nil   // v0.4
        // v0.69i: in an action field the return submits
        // the text AS TYPED (research fix 3) — no
        // corrector stage may rewrite a search query on
        // its way out, and the field gets one clean
        // insert, no delete/insert churn before it. The
        // shipped path below (completeWord first, then
        // the newline, then the new-paragraph shift)
        // still governs ordinary fields, byte for byte.
        if isActionReturnKeyType(textDocumentProxy.returnKeyType ?? .default) {
            localWord = ""
            lastCompletedWord = nil
            textDocumentProxy.insertText("\n")
            recomputeShift()
            updateSuggestions()
            return
        }
        completeWord()
        localWord = ""
        lastCompletedWord = nil   // v0.6: a new line starts a new phrase
        // v0.77i (LABLOG entry #53): the
        // sentence-end sweep on the return path
        // (ordinary fields only — action fields
        // submitted as typed above).
        sentenceEndSweep(doubleSpace: false)
        textDocumentProxy.insertText("\n")
        // v0.70i (LABLOG entry #40): the direct arm that
        // stood here is redundant — the context now ends
        // with the newline, so the recompute derives the
        // new paragraph's capital (and a manual-off
        // latch ends its episode on the class change).
        recomputeShift()
        updateSuggestions()
    }

    @objc private func deleteTapped() {
        tapCursorMoved = false   // v0.51i (T1)
        if emojiSearchOn {
            if !emojiQuery.isEmpty { emojiQuery.removeLast() }
            updateSuggestions()
            return
        }
        pendingUndo = nil   // v0.33i
        pendingPairKey = nil   // v0.47i: dies with pendingUndo
        pendingPatternFrame = nil   // v0.71i: dies with pendingUndo
        pendingMarkUndo = nil   // v0.72i: the mark offer dies too
        pendingVariantKey = nil; pendingBaseChar = nil   // v0.4: base char may be gone
        textDocumentProxy.deleteBackward()
        if !localWord.isEmpty { localWord.removeLast() }
        // v0.70i (LABLOG entry #40): a backspace re-derives
        // the display — deleting the ". " that armed the
        // capital now disarms it (the siN fix);
        // textDidChange would cover this, the explicit
        // call keeps the visuals synchronous with the tap.
        recomputeShift()
        updateSuggestions()
    }

    private func addDeleteHold(to button: KeyButton) {
        let lp = UILongPressGestureRecognizer(target: self, action: #selector(deleteLongPressed(_:)))
        lp.minimumPressDuration = 0.4
        button.addGestureRecognizer(lp)
    }

    @objc private func deleteLongPressed(_ gesture: UILongPressGestureRecognizer) {
        switch gesture.state {
        case .began:
            deleteTimer?.invalidate()
            deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.065, repeats: true) { [weak self] _ in
                guard let self else { return }
                self.tapCursorMoved = false   // v0.51i (T1)
                self.textDocumentProxy.deleteBackward()
                if !self.localWord.isEmpty { self.localWord.removeLast() }
                self.recomputeShift()   // v0.70i: held deletes re-derive too
                self.updateSuggestions()
            }
        case .ended, .cancelled, .failed:
            deleteTimer?.invalidate()
            deleteTimer = nil
        default:
            break
        }
    }

    @objc private func shiftTapped(_ sender: KeyButton) {
        let now = Date()
        // v0.70i (LABLOG entry #40): his taps set the
        // manual latches the recompute honours — an arm
        // by tap persists through backspaces until a
        // letter is typed; a disarm at a sentence start
        // holds while that context holds.
        if let last = lastShiftTap, now.timeIntervalSince(last) < 0.35, shift == .once {
            shift = .locked          // double-tap while shifted = caps lock
            manualOnce = false
            manualOff = false
        } else if shift == .off {
            shift = .once
            manualOnce = true
            manualOff = false
        } else {
            shift = .off
            manualOnce = false
            manualOff = true
        }
        lastShiftTap = now
        applyShiftVisuals()
    }

    @objc private func showNumbers() {
        if logPanelJustOpened { logPanelJustOpened = false; return }
        mode = .numbers; buildKeyboard()
    }
    @objc private func showSymbols() {
        if logPanelJustOpened { logPanelJustOpened = false; return }
        mode = .symbols; buildKeyboard()
    }
    @objc private func showLetters() {
        if logPanelJustOpened { logPanelJustOpened = false; return }
        mode = .letters; buildKeyboard()
    }
    @objc private func showEmoji() {
        if logPanelJustOpened { logPanelJustOpened = false; return }
        mode = .emoji; buildKeyboard()
    }

    // MARK: - Auto-shift (never autocorrect — capitals only)

    /// v0.70i (Corrector Lab Phase 9, LABLOG entry #40
    /// Part A): the shift machine, re-derived from the
    /// text. The shipped autoShiftIfNeeded only ever
    /// ARMED (off -> once on ". "/"! "/"? "/"\\n"/empty)
    /// and nothing ever disarmed: Brian's S127 "siN" —
    /// a double space armed shift, he deleted the ". ",
    /// and the arm survived into his next letter. The
    /// corrected machine recomputes the display from
    /// the text before the cursor on every change,
    /// honouring his manual taps through two latches:
    /// manualOnce (armed by tap; persists through
    /// backspaces until a letter is typed or the
    /// cursor moves) and manualOff (disarmed at a
    /// sentence start; holds while that context holds,
    /// clears when the context class changes). Caps
    /// lock is never touched. Cursor-move and reopen
    /// triggers clear both latches first. Bench: the
    /// shipped machine showed 42 wrong displays over
    /// 42 enumerated scenarios (25 capital-where-
    /// lowercase, 17 lowercase-where-capital); this
    /// machine shows 0, and the siN replay yields
    /// "sin". Named conventions: an emoji at a
    /// sentence start counts as content (next letter
    /// lowercase); abbreviation periods ("e.g. ") arm,
    /// as shipped.
    private func recomputeShift(cursorMove: Bool = false) {
        if shift == .locked { return }
        if cursorMove {
            manualOnce = false
            manualOff = false
        }
        if manualOnce {
            setShift(.once)
            return
        }
        let ss = isSentenceStart(textDocumentProxy.documentContextBeforeInput ?? "")
        if manualOff {
            if ss {
                setShift(.off)
                return
            }
            manualOff = false
        }
        setShift(ss ? .once : .off)
    }

    private func setShift(_ s: Shift) {
        guard shift != s else { return }
        shift = s
        applyShiftVisuals()
    }

    /// Is the cursor at a sentence start? Empty
    /// context, a Spanish opening mark (¡/¿) directly
    /// before the cursor, a newline (with optional
    /// indent spaces after it), or sentence-ending
    /// punctuation (. ! ? …) followed by space(s) —
    /// closers ("'”’)]») after sentence punctuation
    /// count too. No trailing space means mid-flow:
    /// not a sentence start. (LABLOG entry #40's
    /// predicate, verbatim.)
    private func isSentenceStart(_ ctx: String) -> Bool {
        guard let last = ctx.last else { return true }
        if last == "¡" || last == "¿" { return true }
        var t = ctx
        while t.last == " " { t.removeLast() }
        guard let tl = t.last else { return true }
        if tl == "\n" { return true }
        if t.count == ctx.count { return false }
        let sentEnd: Set<Character> = [".", "!", "?", "…"]
        if sentEnd.contains(tl) { return true }
        let closers: Set<Character> = ["\"", "'", "”", "’", ")", "]", "»"]
        if closers.contains(tl), t.count >= 2,
           sentEnd.contains(t[t.index(t.endIndex, offsetBy: -2)]) {
            return true
        }
        return false
    }
}
