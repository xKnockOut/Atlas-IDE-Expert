/// <summary>Ansicht der Issue-Meldungen: Einblendung über der IDE, Bilder der Personen und Zustand des IDE-Fensters.
/// </summary>
/// <remarks>
/// Ansicht der Issue-Meldungen (#1271): Einblendung über der IDE und Zustand des IDE-Fensters. Die Steuerung
/// (Atlas.IDE.Tracker.Issues.IdeNotify) holt sie über TAtlasTrackerViews.Notice, die Shell setzt die VCL-Fassung
/// aus Hosting. Wer die Meldung ausgelöst hat, zeichnet nur die Ansicht: in der Einblendung selbst, in der
/// Benachrichtigungszentrale über das Bild aus PictureOf.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Notice;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Notifications.Contract,
  Atlas.IDE.Tracker.Issues.Contract;

type
  IAtlasNoticeView = interface
    ['{C673E8C0-F812-492A-B2B1-D0390104E8A3}']
    /// <summary>Einblendung mit Titel, Text und einer Schaltfläche AAction; AOnAction beim Klick darauf. Links steht,
    /// wer sie ausgelöst hat (APerson); ohne Anmeldenamen niemand. Eine neue Einblendung ersetzt die alte.</summary>
    procedure ShowNotice(const ATitle, AText, AAction: string; const APerson: TAtlasTrackerUser;
      const AOnAction: TProc);
    /// <summary>Einblendung schließen und freigeben.</summary>
    procedure CloseNotice;
    /// <summary>Ist die IDE minimiert?</summary>
    function Minimized: Boolean;
    /// <summary>Bild von APerson (Foto oder Initialen) für die Benachrichtigungszentrale; nil ohne Anmeldenamen und
    /// ohne Personenbilder (issues.avatars). Wer es hält, gibt es mit dem Abmelden des Trackers frei.</summary>
    function PictureOf(const APerson: TAtlasTrackerUser): TAtlasNotificationPicture;
    /// <summary>AChanged im Hauptthread rufen, wenn Bilder aus PictureOf anders aussehen oder wenn Personenbilder ein-
    /// oder ausgeschaltet wurden; ersetzt den vorigen Empfänger, nil meldet ihn ab.</summary>
    procedure WatchPictures(const AChanged: TProc);
  end;

implementation

end.
