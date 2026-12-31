/// <summary>Vertrag der Marken an den Editor-Reitern: die Dienste der Shell als Methodenreferenzen.</summary>
/// <remarks>
/// Vertrag der Marken an den Editor-Reitern (#563): die Dienste, die die Shell dem Hosting reicht. Das Hosting kennt
/// weder die Open Tools API noch den Problemspeicher; was die IDE und Atlas wissen, kommt über diese Methodenreferenzen
/// herein (Steuerelement der Reiter, Zählung je Reiter, Stand der Befunde, Einstellung, Protokoll).
/// Nur Werte und benannte Methodenreferenzen, keine Klassen.</remarks>
unit Atlas.IDE.Build.TabMarkers.Contract;

interface

uses
  System.Classes,
  System.SysUtils,
  Atlas.IDE.Build.TabMarkers.Contract.Marks;

type
  /// <summary>Steuerelement der Reiter des obersten Editorfensters; nil ohne Editorfenster.</summary>
  TAtlasTabControlFunc = reference to function: TComponent;

  /// <summary>Fehler und Warnungen je Reiter nach AMode: ein Eintrag je Beschriftung in ACaptions, in derselben
  /// Reihenfolge (Reiter ohne Datei, etwa die Willkommensseite, zählen null).</summary>
  TAtlasTabCountsFunc = reference to function(const ACaptions: TArray<string>;
    AMode: TAtlasTabMarkMode): TArray<TAtlasTabCounts>;

  TAtlasTabMarkerServices = record
    TabControl: TAtlasTabControlFunc;
    CountsFor: TAtlasTabCountsFunc;
    /// <summary>Wächst mit jeder Änderung der Befunde und Meldungen; -1, wenn es keinen Stand gibt.</summary>
    Version: TFunc<Integer>;
    /// <summary>Einstellung build.tabMarkers.</summary>
    Mode: TFunc<TAtlasTabMarkMode>;
    /// <summary>Zeile ins Diagnoseprotokoll (englisch, nicht übersetzt).</summary>
    Log: TProc<string>;
  end;

implementation

end.
