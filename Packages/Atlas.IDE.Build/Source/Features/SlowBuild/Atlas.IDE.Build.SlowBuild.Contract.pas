/// <summary>Vertrag von „Build-Dauer im Blick behalten“: Ablauf, Änderungen, Delta und Dienste als
/// Methodenreferenzen.</summary>
/// <remarks>
/// Vertrag von „Build-Dauer im Blick behalten“ (#570): was der Ablauf von der IDE braucht, als Methodenreferenzen.
/// Die Bewertung selbst ist reine Rechnung (Atlas.IDE.Build.Framework.BuildReport.Assessment); der Ablauf verbindet das Urteil des
/// Meldungsverlaufs (#518) mit den Quelltextänderungen aus den Schnappschüssen (#555) zu einer Meldung
/// (IAtlasSlowBuildNotes, erfüllt von Atlas.IDE.Build.SlowBuild.Providers.Notes).</remarks>
unit Atlas.IDE.Build.SlowBuild.Contract;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Framework.BuildReport.Contract;

type
  {$SCOPEDENUMS ON}
  TAtlasSlowBuildChangeKind = (Changed, Added, Removed);
  {$SCOPEDENUMS OFF}

  /// <summary>Eine Quelltextänderung seit dem vorigen gemerkten Stand (die Shell übersetzt sie aus #555).</summary>
  TAtlasSlowBuildChange = record
    Kind: TAtlasSlowBuildChangeKind;
    FileName: string;
  end;

  /// <summary>Was der Server beim Merken des Stands über die Änderungen seit dem vorigen sagte.</summary>
  TAtlasSlowBuildDelta = record
    Project: string;
    /// <summary>Wann das Merken angestoßen wurde; ordnet die Änderungen dem Build zu.</summary>
    Time: TDateTime;
    /// <summary>Es gab einen vorigen Stand zum Vergleich.</summary>
    Known: Boolean;
    Changes: TArray<TAtlasSlowBuildChange>;
  end;

  TAtlasSlowBuildServices = record
    /// <summary>Zeile in die Gruppe Atlas des Meldungsfensters.</summary>
    Message: TProc<string>;
    /// <summary>Dezimalzeichen der Dauer.</summary>
    Decimal: TFunc<Char>;
    /// <summary>Werden Schnappschüsse gemerkt (build.snapshots über 0)? Nur dann wartet der Hinweis auf die
    /// Änderungen.</summary>
    CausesAvailable: TFunc<Boolean>;
  end;

  /// <summary>Verbindet das Urteil über einen Build mit seinen Änderungen zu einem Hinweis. Nur im
  /// Hauptthread.</summary>
  IAtlasSlowBuildNotes = interface
    ['{09DF565E-113F-4066-B1FC-7307F87464EC}']
    /// <summary>Ein Build war langsamer als der Median der Vergleichsbuilds.</summary>
    procedure Slow(const ABuild: TAtlasBuildRecord; const AVerdict: TAtlasSlowBuildVerdict);
    /// <summary>Der Server nannte die Änderungen seit dem vorigen Stand.</summary>
    procedure Delta(const ADelta: TAtlasSlowBuildDelta);
  end;

implementation

end.
