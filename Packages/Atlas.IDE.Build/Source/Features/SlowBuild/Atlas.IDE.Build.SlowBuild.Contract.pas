/// <summary>Vertrag von „Build-Dauer im Blick behalten“: Änderungen, Delta und Dienste als
/// Methodenreferenzen.</summary>
/// <remarks>
/// Vertrag von „Build-Dauer im Blick behalten“ (#570): was der Ablauf von der IDE braucht, als Methodenreferenzen.
/// Die Bewertung selbst ist reine Rechnung (Atlas.Plugin.Build.SlowBuild); der Ablauf verbindet das Urteil des
/// Meldungsverlaufs (#518) mit den Quelltextänderungen aus den Schnappschüssen (#555) zu einer Meldung.</remarks>
unit Atlas.IDE.Build.SlowBuild.Contract;

interface

uses
  System.SysUtils;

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

implementation

end.
