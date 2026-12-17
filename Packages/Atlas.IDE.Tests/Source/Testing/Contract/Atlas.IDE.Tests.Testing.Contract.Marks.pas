/// <summary>Marken des Moduls Tests in der Rinne: was an einer Zeile steht und was der Tooltip sagt.</summary>
/// <remarks>
/// Marken des Moduls Tests in der Rinne (Testabdeckung #275, Mutationslauf #1460, Zweigabdeckung #2617): was an
/// einer Zeile steht und was der Tooltip sagt. Die Shell zeichnet sie als Schicht der gemeinsamen Rinne von
/// Base.</remarks>
unit Atlas.IDE.Tests.Testing.Contract.Marks;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Farbe einer Marke: gut (grün), schlecht (rot), neutral (grau).</summary>
  TAtlasTestMarkTone = (Good, Bad, Neutral);

  /// <summary>Form einer Zweigmarke (#2617): halb gefüllt, wenn eine Seite einer Bedingung nie lief, hohl für einen
  /// Zweig von case, der nie lief.</summary>
  TAtlasTestBranchGlyph = (Half, Hollow);

  /// <summary>Marken einer Art; alle Aufrufe im Hauptthread.</summary>
  IAtlasTestsMarks = interface
    ['{8E783FD4-7004-430F-BC58-B6FCA07984BB}']
    /// <summary>Einstellung an und etwas zu zeigen.</summary>
    function Wanted: Boolean;
    /// <summary>Oberer Editor zeigt AFileName mit AText: neu verankern.</summary>
    procedure Track(const AFileName, AText: string; AOpened: Boolean);
    /// <summary>Hat AFileName Marken (ohne IDE-Aufrufe)?</summary>
    function HasMarks(const AFileName: string): Boolean;
    /// <summary>Marke an ALine (0-basiert) und ihre Farbe; False ohne.</summary>
    function MarkAt(const AFileName: string; ALine: Integer; out ATone: TAtlasTestMarkTone): Boolean;
    /// <summary>Überschrift und Text des Tooltips; False ohne Marke.</summary>
    function TipText(const AFileName: string; ALine: Integer; out ATitle, AText: string): Boolean;
  end;

  /// <summary>Zweigmarken (#2617): wie IAtlasTestsMarks, dazu die Form der Marke an einer Zeile.</summary>
  IAtlasTestsBranchMarks = interface(IAtlasTestsMarks)
    ['{3B6F2A5E-91C4-4D0B-8E57-6A1D0C9F4E72}']
    /// <summary>Form der Marke an ALine (0-basiert); gilt nach MarkAt mit True.</summary>
    function GlyphAt(const AFileName: string; ALine: Integer): TAtlasTestBranchGlyph;
  end;

implementation

end.
