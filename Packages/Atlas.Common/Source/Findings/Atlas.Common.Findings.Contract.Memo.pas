/// <summary>Vertrag des gemeinsamen Speichers der Treffer der Prüfregeln.</summary>
/// <remarks>
/// IRuleFindingsMemo setzt Atlas.Common.Findings.Providers.Memo um.</remarks>
unit Atlas.Common.Findings.Contract.Memo;

interface

uses
  Atlas.Common.Findings.Contract;

type
  /// <summary>Rechnet die Treffer der Prüfregeln einer Datei.</summary>
  TRuleFindingsRun = reference to function: TArray<TRuleFinding>;

  /// <summary>Zuletzt gerechnete Treffer der Prüfregeln je Datei und Text.</summary>
  IRuleFindingsMemo = interface
    ['{4C7E9A21-6B3D-4F85-A0C2-9E1D7B53F468}']
    /// <summary>Treffer für AFileName mit genau dem Text AText ablegen.</summary>
    procedure Put(const AFileName, AText: string; const AFindings: TArray<TRuleFinding>);
    /// <summary>Abgelegte Treffer, wenn der Eintrag zu AFileName genau zu AText gehört.</summary>
    function TryGet(const AFileName, AText: string; out AFindings: TArray<TRuleFinding>): Boolean;
    /// <summary>Treffer für AFileName mit dem Text AText: abgelegte, die eines laufenden Laufs am selben Text
    /// (wartet darauf) oder mit ARun selbst gerechnete (legt sie ab). ACancelled (nil = nie) beendet das Warten
    /// mit ERuleCheckCancelled.</summary>
    function Obtain(const AFileName, AText: string; const ARun: TRuleFindingsRun;
      const ACancelled: TRuleCancelled): TArray<TRuleFinding>;
    /// <summary>Wie Obtain, aber ohne eigenen Lauf: abgelegte Treffer oder die eines laufenden Laufs am selben Text
    /// (wartet darauf). False, wenn weder abgelegt ist noch ein Lauf rechnet oder der Lauf scheitert; ACancelled
    /// beendet das Warten mit ERuleCheckCancelled.</summary>
    function Await(const AFileName, AText: string; const ACancelled: TRuleCancelled;
      out AFindings: TArray<TRuleFinding>): Boolean;
    /// <summary>Einstellungen, Index oder andere Dateien haben sich geändert: Obtain rechnet jede Datei beim nächsten
    /// Mal neu; TryGet und Await liefern bis dahin die alten Treffer.</summary>
    procedure Expire;
  end;

implementation

end.
