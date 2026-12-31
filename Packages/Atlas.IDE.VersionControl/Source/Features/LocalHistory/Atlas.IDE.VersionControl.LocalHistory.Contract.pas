/// <summary>Vertrag des lokalen Verlaufs in der IDE: Zugang zum Verlauf des geöffneten Ordners für Fenster und Befehle.
/// </summary>
/// <remarks>
/// #4005: Der Aufzeichner hält Speichern und Marken fest und führt alle Aufrufe der Ablage (Atlas.Plugin.LocalHistory)
/// nacheinander im Hintergrund aus. Fenster und Befehle erreichen die Ablage nur über IAtlasLocalHistoryAccess; so
/// bleibt die Reihenfolge der Ereignisse erhalten, und der Hauptthread liest und packt keine Dateien.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Contract;

interface

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store;

type
{$SCOPEDENUMS ON}
  /// <summary>Gibt es einen Verlauf zum geöffneten Projekt?</summary>
  TAtlasLocalHistoryAvailability = (
    /// <summary>Ja.</summary>
    Ready,
    /// <summary>Der Verlauf ist abgeschaltet (vcs.localHistory).</summary>
    Off,
    /// <summary>Kein Projekt offen oder das Projekt ist noch nicht gespeichert.</summary>
    NoFolder);
{$SCOPEDENUMS OFF}

  /// <summary>Zugang zum Verlauf des geöffneten Ordners. Nur im Hauptthread.</summary>
  IAtlasLocalHistoryAccess = interface
    ['{0B22C348-C43E-48AF-B663-202DA67ED42D}']
    /// <summary>Gibt es gerade einen Verlauf?</summary>
    function Availability: TAtlasLocalHistoryAvailability;
    /// <summary>Ordner des Verlaufs mit vollem Pfad; '' ohne.</summary>
    function Root: string;
    /// <summary>Reiht AWork hinter allen schon gemeldeten Ereignissen ein und führt es im Hintergrund mit dem Verlauf
    /// des jetzt geöffneten Ordners aus, danach ADone im Hauptthread. False ohne Verlauf; dann laufen beide nicht.
    /// Nach dem Ende des Moduls oder einem Wechsel des Ordners kommt ADone nicht mehr.</summary>
    function Run(const AWork: TProc<IAtlasLocalHistory>; const ADone: TProc): Boolean;
    /// <summary>Setzt die Marke AMark mit den Texten der ungespeicherten Puffer des Ordners und den Projektdateien.
    /// ADone bekommt im Hauptthread das Ergebnis; False und kein ADone ohne Verlauf.</summary>
    function SetMark(const AMark: TAtlasLocalHistoryMark; const ADone: TProc<TAtlasLocalHistoryOutcome>): Boolean;
    /// <summary>Führt AApply sofort aus, ohne dass daraus eine Marke „vor Atlas-Umbau“ entsteht: Die Rücknahme setzt
    /// ihre eigene.</summary>
    procedure WithoutEditMark(const AApply: TProc);
    /// <summary>Ruft AChanged im Hauptthread auf, wenn Stände dazukamen, der Ordner wechselte oder der Verlauf an- oder
    /// abgeschaltet wurde. Ergebnis: Kennung für RemoveListener.</summary>
    function AddListener(const AChanged: TProc): Integer;
    /// <summary>Beendet die Meldungen an AListener; eine unbekannte Kennung ist erlaubt.</summary>
    procedure RemoveListener(AListener: Integer);
  end;

  /// <summary>Befehl „Marke setzen …“: nach dem Namen fragen und setzen.</summary>
  IAtlasLocalHistoryOwnMark = interface
    ['{48C6F1D3-7B0E-4A95-9E52-C1D83F6A7B20}']
    /// <summary>Fragt mit AAskName nach dem Namen ('' = abgebrochen) und setzt die Marke in AAccess. ADone bekommt im
    /// Hauptthread den Namen und das Ergebnis. False und kein ADone ohne Namen und ohne Verlauf, auch wenn er während
    /// der Frage endet.</summary>
    function Ask(const AAccess: IAtlasLocalHistoryAccess; const AAskName: TFunc<string>;
      const ADone: TProc<string, TAtlasLocalHistoryOutcome>): Boolean;
  end;

implementation

end.
