/// <summary>Ansicht der Issue-Meldungen: Einblendung über der IDE und Zustand des IDE-Fensters.</summary>
/// <remarks>
/// Ansicht der Issue-Meldungen (#1271): Einblendung über der IDE und Zustand des IDE-Fensters. Die Steuerung
/// (Atlas.IDE.Tracker.Issues.IdeNotify) holt sie über TAtlasTrackerViews.Notice, die Shell setzt die VCL-Fassung
/// aus Hosting.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Notice;

interface

uses
  System.SysUtils;

type
  IAtlasNoticeView = interface
    ['{C673E8C0-F812-492A-B2B1-D0390104E8A3}']
    /// <summary>Einblendung mit Titel, Text und einer Schaltfläche AAction; AOnAction beim Klick darauf. Eine neue
    /// Einblendung ersetzt die alte.</summary>
    procedure ShowNotice(const ATitle, AText, AAction: string; const AOnAction: TProc);
    /// <summary>Einblendung schließen und freigeben.</summary>
    procedure CloseNotice;
    /// <summary>Ist die IDE minimiert?</summary>
    function Minimized: Boolean;
  end;

implementation

end.
