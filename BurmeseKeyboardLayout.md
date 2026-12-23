Build a custom on-screen Myanmar (Burmese) Unicode virtual keyboard widget in Flutter that strictly replicates the standard Gboard Myanmar Unicode (Myanmar3) 4-row layout.

### Strict Rules & Requirements:
1. **Do NOT use Zawgyi encoding.** Use strictly standard Myanmar Unicode block (`U+1000` to `U+109F`).
2. **Do NOT guess key positions.** Use the exact 4-row character matrices defined below.
3. **Architecture:** Build a reusable Flutter widget (`MyanmarKeyboard`) that accepts a `TextEditingController` (or custom `onKeyTap(String text)` and `onBackspace()` callbacks) so it works seamlessly with any `TextField` without triggering the native OS keyboard (`readOnly: true, showCursor: true`).
4. **Unicode Text Insertion & Deletion:** 
   - Append the exact Unicode code point when a key is tapped.
   - For Backspace, delete the last UTF-16 code unit (`text.substring(0, text.length - 1)`), NOT a whole grapheme cluster, so users can delete individual diacritics/vowels (e.g., deleting `ေ` from `မေ` leaves `မ`).
5. **Dotted Circle Removal:** In the UI key labels, display diacritics/vowels cleanly (strip any placeholder `◌` `U+25CC` if used in labels, and NEVER insert `U+25CC` into the `TextEditingController`).

### Exact Gboard Myanmar Layout Matrices:

#### Layer 1: Normal (Unshifted) - 4 Rows
- **Row 1 (11 keys):** `['ဆ', 'တ', 'န', 'မ', 'အ', 'ပ', 'က', 'င', 'သ', 'စ', 'ဟ']`
- **Row 2 (11 keys):** `['ေ', 'ျ', 'ိ', '်', 'ါ', '့', 'ြ', 'ု', 'ူ', 'း', 'ဒ']`
- **Row 3 (10 keys):** `['ဖ', 'ထ', 'ခ', 'လ', 'ဘ', 'ည', 'ာ', 'ယ', 'ရ', 'ဝ']`
- **Row 4 (Action & Extra Consonants):** `[SHIFT_KEY, 'ဂ', 'ဟ', 'ဥ', 'ဦ', '၎', '၏', '၌', '၍', BACKSPACE_KEY]`
- **Row 5 (Bottom Bar):** `[SYMBOLS_KEY ('?၁၂၃'), ',', SPACE_KEY ('မြန်မာ'), '.', ENTER_KEY]`

#### Layer 2: Shifted (`⇧` Active) - 4 Rows
- **Row 1 (11 keys):** `['ဈ', 'တ', 'ဏ', 'မ', 'ဣ', 'ပ', 'က', 'င', 'သ', 'စ', 'ဩ']`
- **Row 2 (11 keys):** `['ဗ', 'ှ', 'ီ', '္', 'ွ', 'ံ', 'ဲ', 'ု', 'ူ', 'း', 'ဓ']`
- **Row 3 (10 keys):** `['ဇ', 'ဌ', 'ဃ', 'ဠ', 'ဗ', 'ဉ', 'ဦ', 'ယ', 'ဎ', 'ဝ']`
- **Row 4 (Action & Rare Consonants):** `[SHIFT_KEY, 'ဂ', 'ဋ', 'ဍ', 'ဎ', 'ဧ', 'ဪ', 'ဿ', 'ဣ', BACKSPACE_KEY]`
- **Row 5 (Bottom Bar):** `[SYMBOLS_KEY ('?၁၂၃'), '၊', SPACE_KEY ('မြန်မာ'), '။', ENTER_KEY]`

*(Note on `U+1039` vs `U+103A`: Row 2 Key 4 in Normal is Asat `်` (`\u103A`). Row 2 Key 4 in Shifted is Virama/Pat-sint stacker `္` (`\u1039`). Keep them strictly distinct.)*

#### Layer 3: Symbols & Burmese Numbers (`?၁၂၃`)
- **Row 1:** `['၁', '၂', '၃', '၄', '၅', '၆', '၇', '၈', '၉', '၀']`
- **Row 2:** `['@', '#', 'ကျပ်', '_', '&', '-', '+', '(', ')', '/']`
- **Row 3:** `['=', '*', '"', '\'', ':', ';', '!', '?', '၊', '။']`
- **Row 4:** `[ABC_KEY ('ကခဂ'), ',', SPACE_KEY, '.', BACKSPACE_KEY]`

### UI & Styling Guidelines (Gboard Material 3 Look):
- Background color: Light gray (`#ECEFF1` or `Theme.of(context).colorScheme.surfaceContainerHighest`).
- Character keys: White rounded rectangles (`BorderRadius.circular(6)`), subtle bottom shadow (`elevation: 1`), dark text (`#1F1F1F`), font family supporting Myanmar Unicode (`NotoSansMyanmar` or system default), font size `18`.
- Function keys (Shift, Backspace, `?၁၂၃`, Enter): Slightly darker keycap (`#CFD8DC`), with Enter key highlighted in primary accent color (`#1A73E8`).
- Key height: ~`46.0` logical pixels with `4.0` horizontal/vertical spacing, wrapped inside a `SafeArea(top: false)`.
- Include a visual popup preview bubble above the pressed key on `onTapDown` / `onPanUpdate` just like Gboard.
