/// <summary>Vertrag zwischen Modulen: Abschnitte des Reiters „Atlas“ unter dem Editor.</summary>
/// <remarks>
/// Vertrag zwischen Modulen (#2654, Modulregeln 2, 3, 4 und 6): Abschnitte des Reiters „Atlas“ unter dem Editor,
/// dem Steckbrief einer Unit. Base stellt den Reiter (Unteransicht der IDE neben Code, Design und Verlauf); jedes Modul
/// stellt seine Abschnitte als IAtlasUnitProfileSection über seinen Scope bereit (Analysis: Kopf, Metriken,
/// Abhängigkeiten; Rules: Befunde; Tests; Help: Doku). Fehlt ein Modul, fehlt nur sein Abschnitt; der Reiter hört auf
/// die Registry und ruft nach dem Zurückziehen nichts mehr am Modul.
/// Blöcke und Zeilen stehen im Contract des Plugin-Features UnitProfile, mit dem Atlas.Plugin.UnitProfile.Layout
/// rechnet; hier stehen sie als Alias, damit ein Modul nur gegen diese Unit baut. Nur Interfaces, Records und
/// Methodenreferenzen, kein Code und kein Framework. Alle Aufrufe im Hauptthread.</remarks>
unit Atlas.IDE.Base.Foundation.UnitProfile;

interface

uses
  Atlas.Plugin.UnitProfile.Contract;

type
  TAtlasUnitProfileMark = Atlas.Plugin.UnitProfile.Contract.TAtlasUnitProfileMark;
  TAtlasUnitProfileItem = Atlas.Plugin.UnitProfile.Contract.TAtlasUnitProfileItem;
  TAtlasUnitProfileItems = Atlas.Plugin.UnitProfile.Contract.TAtlasUnitProfileItems;
  TAtlasUnitProfileBlock = Atlas.Plugin.UnitProfile.Contract.TAtlasUnitProfileBlock;
  TAtlasUnitProfileSectionInfo = Atlas.Plugin.UnitProfile.Contract.TAtlasUnitProfileSectionInfo;

  /// <summary>Antwort eines Abschnitts; im Hauptthread, höchstens einmal je Load.</summary>
  TAtlasUnitProfileDone = reference to procedure(const ABlock: TAtlasUnitProfileBlock);

  /// <summary>Ein Abschnitt des Reiters „Atlas“.</summary>
  IAtlasUnitProfileSection = interface
    /// <summary>Beschreibung des Abschnitts.</summary>
    ['{4D8A2C6E-1F93-4B57-A0E2-7C5B9D3F6A14}']
    function Info: TAtlasUnitProfileSectionInfo;
    /// <summary>Block zur Unit AFileName erst jetzt laden (beim Zeigen des Reiters, nach dem Speichern) und über
    /// ADone liefern, auch sofort. Ohne Daten (Server aus, Zeitüberschreitung) ein Block mit Empty.</summary>
    procedure Load(const AFileName: string; const ADone: TAtlasUnitProfileDone);
    /// <summary>Knopf des Blocks (ActionCaption) zur Unit AFileName gedrückt.</summary>
    procedure Act(const AFileName: string);
  end;

implementation

end.
