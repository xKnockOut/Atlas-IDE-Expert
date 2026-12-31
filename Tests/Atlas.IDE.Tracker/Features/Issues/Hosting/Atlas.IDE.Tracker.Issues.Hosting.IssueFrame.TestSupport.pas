unit Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.TestSupport;

// Gemeinsames der Tests am Fenster „Atlas-Issue“: der Frame mit den Entscheidungen der Vorschau
// (aus Root, vom Test übergeben).

interface

uses
  Vcl.Forms,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame;

/// <summary>Frame mit den Entscheidungen ARules der Vorschau, wie ihn die Steuerung anbindet.</summary>
function NewFrame(AHost: TForm; ARules: IAtlasIssueViewRules): TAtlasIssueFrame;

/// <summary>Löst die Ereignisse von AFrame und gibt AHost samt Frame frei; beide sind danach nil.</summary>
procedure ReleaseFrame(var AHost: TForm; var AFrame: TAtlasIssueFrame);

implementation

uses
  System.SysUtils;

function NewFrame(AHost: TForm; ARules: IAtlasIssueViewRules): TAtlasIssueFrame;
begin
  Result := TAtlasIssueFrame.Create(AHost);
  Result.SetRules(ARules);
end;

procedure ReleaseFrame(var AHost: TForm; var AFrame: TAtlasIssueFrame);
begin
  AFrame.SetEvents(Default(TAtlasIssueViewEvents));
  AFrame := nil;
  FreeAndNil(AHost);
end;

end.
