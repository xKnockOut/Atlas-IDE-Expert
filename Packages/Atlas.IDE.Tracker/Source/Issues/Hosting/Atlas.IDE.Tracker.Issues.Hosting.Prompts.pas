/// <summary>Rückfragen und Zwischenablage des Trackers mit der VCL.</summary>
/// <remarks>
/// Rückfragen und Zwischenablage des Trackers mit der VCL (IAtlasTrackerPrompts, #3093); die Shell legt sie an.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.Prompts;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Prompts;

type
  TAtlasTrackerPrompts = class(TInterfacedObject, IAtlasTrackerPrompts)
  public
    /// <inheritdoc/>
    function Confirm(const AText: string): Boolean;
    /// <inheritdoc/>
    function ConfirmRisk(const AText: string): Boolean;
    /// <inheritdoc/>
    procedure Inform(const AText: string);
    /// <inheritdoc/>
    procedure Warn(const AText: string);
    /// <inheritdoc/>
    function AskText(const ACaption, APrompt: string; var AValue: string): Boolean;
    /// <inheritdoc/>
    function AskCiLogin(const AServer: string; AUserOptional: Boolean; var AUser, AToken: string): Boolean;
    /// <inheritdoc/>
    function AskToken(const ATitle, ALabel: string; var AToken: string): Boolean;
    /// <inheritdoc/>
    function CopyText(const AText: string): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  Vcl.Dialogs,
  Vcl.Clipbrd,
  Atlas.Vcl.Forms.HiddenQuery,
  Atlas.IDE.Tracker.Issues.Hosting.CiLogin;

{ TAtlasTrackerPrompts }

function TAtlasTrackerPrompts.Confirm(const AText: string): Boolean;
begin
  Result := MessageDlg(AText, mtConfirmation, [mbYes, mbNo], 0) = mrYes;
end;

function TAtlasTrackerPrompts.ConfirmRisk(const AText: string): Boolean;
begin
  Result := MessageDlg(AText, mtConfirmation, [mbYes, mbNo], 0, mbNo) = mrYes;
end;

procedure TAtlasTrackerPrompts.Inform(const AText: string);
begin
  MessageDlg(AText, mtInformation, [mbOK], 0);
end;

procedure TAtlasTrackerPrompts.Warn(const AText: string);
begin
  MessageDlg(AText, mtWarning, [mbOK], 0);
end;

function TAtlasTrackerPrompts.AskText(const ACaption, APrompt: string; var AValue: string): Boolean;
begin
  Result := InputQuery(ACaption, APrompt, AValue);
end;

function TAtlasTrackerPrompts.AskCiLogin(const AServer: string; AUserOptional: Boolean; var AUser, AToken: string):
  Boolean;
begin
  Result := TAtlasCiLoginPrompt.Ask(AServer, AUserOptional, AUser, AToken);
end;

function TAtlasTrackerPrompts.AskToken(const ATitle, ALabel: string; var AToken: string): Boolean;
begin
  Result := TAtlasHiddenQuery.Ask(ATitle, ALabel, AToken);
end;

function TAtlasTrackerPrompts.CopyText(const AText: string): Boolean;
begin
  Result := True;
  try
    Clipboard.AsText := AText;
  except
    // Zwischenablage gerade von einem anderen Programm belegt.
    on EClipboardException do
    begin
      Result := False;
    end;
  end;
end;

end.
