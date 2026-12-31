/// <summary>Gemeinsame Teile der Regeln für Speicher und Lebensdauer verwalteter Typen.</summary>
/// <remarks>
/// Texte der Regeln unter RtlTypePatterns.Memory; angemeldet werden sie hier.
/// </remarks>
unit Rules.Internals.Builtin.RtlTypePatterns.Memory.Shared;

interface

uses
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TRtlTypePatternsMemoryText = (Title, IsManaged, Contains, Overwrites, CopiesRefs, Uninitialized, NotReleased,
    ThreadvarTitle, ContainsParen, ThreadvarLeak, PCharTitle, StoreIntermediate, TemporaryNow, TemporaryLater,
    CreateProcessTitle, CopyCommandLine, MayBeConstant, ParamConstant, ConstantCommandLine, ConcatCommandLine,
    CallUniqueString);

const
  cTexts: array[TRtlTypePatternsMemoryText] of TAtlasText = (
    (De: 'FillChar, Move oder GetMem auf verwaltete Typen'; En: 'FillChar, Move or GetMem on managed types'),
    (De: '%s ist ein verwalteter Typ'; En: '%s is a managed type'),
    (De: '%s enthält %s'; En: '%s contains %s'),
    (De: 'überschreibt die Referenzen ohne Freigabe (Leck, ggf. Zugriffsverletzung).';
     En: 'overwrites the references without release (leak, possibly access violation).'),
    (De: 'kopiert die Referenzen ohne Referenzzählung (doppelte Freigabe, ggf. Zugriffsverletzung).';
     En: 'copies the references without reference counting (double release, possibly access violation).'),
    (De: 'lässt die Referenzen uninitialisiert (Zugriffsverletzung beim ersten Zuweisen); New oder Initialize ' +
      'verwenden.';
     En: 'leaves the references uninitialized (access violation on the first assignment); use New or Initialize.'),
    (De: 'gibt die Referenzen nicht frei (Leck); Dispose oder Finalize verwenden.';
     En: 'does not release the references (leak); use Dispose or Finalize.'),
    (De: 'threadvar mit verwaltetem Typ'; En: 'threadvar with managed type'),
    (De: '%s (enthält %s)'; En: '%s (contains %s)'),
    (De: 'threadvar mit %s wird beim Thread-Ende nicht finalisiert (Leck je Thread).';
     En: 'threadvar with %s is not finalized at thread end (leak per thread).'),
    (De: 'PChar auf einen temporären String'; En: 'PChar to a temporary string'),
    (De: 'Zwischenergebnis in %s ablegen'; En: 'Store intermediate result in %s'),
    (De: 'Der Ausdruck %s ist temporär; %s zeigt nach dieser Zeile auf freigegebenen Speicher.';
     En: 'The expression %s is temporary; %s points to released memory after this line.'),
    (De: 'Der Ausdruck %s ist temporär; %s liest den Zeiger erst später aus freigegebenem Speicher.';
     En: 'The expression %s is temporary; %s reads the pointer later from released memory.'),
    (De: 'CreateProcess mit unveränderlicher Befehlszeile'; En: 'CreateProcess with immutable command line'),
    (De: 'Befehlszeile in eine lokale Variable kopieren und UniqueString aufrufen';
     En: 'Copy the command line into a local variable and call UniqueString'),
    (De: '%s schreibt in die Befehlszeile; %s kann auf einen konstanten String verweisen und ist ohne UniqueString ' +
      'nicht beschreibbar.';
     En: '%s writes to the command line; %s can refer to a constant string and is not writable without UniqueString.'),
    (De: '%s schreibt in die Befehlszeile; der Parameter %s kann ein konstanter String sein und ist ohne ' +
      'UniqueString nicht beschreibbar.';
     En: '%s writes to the command line; the parameter %s can be a constant string and is not writable without ' +
      'UniqueString.'),
    (De: '%s schreibt in die Befehlszeile; ein konstanter String ist nicht beschreibbar.';
     En: '%s writes to the command line; a constant string is not writable.'),
    (De: '%s schreibt in die Befehlszeile; ist der andere Teil leer, liefert die Verkettung das konstante Literal, ' +
      'das nicht beschreibbar ist.';
     En: '%s writes to the command line; if the other part is empty, the concatenation returns the constant literal, ' +
      'which is not writable.'),
    (De: 'UniqueString(%s) davor aufrufen'; En: 'Call UniqueString(%s) before it'));

{$SCOPEDENUMS OFF}

implementation

uses
  System.SysUtils;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.RtlTypePatterns.Memory.Shared', cTexts);

end.
