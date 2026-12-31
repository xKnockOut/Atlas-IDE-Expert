/// <summary>„Regellücken …“ in der IDE: zeigt den Dialog, danach den Minimalfall, und meldet Lücken nach einem Bau in
/// der Meldungsansicht.</summary>
/// <remarks>
/// „Regellücken …“ (#3933) in der IDE:
/// - Execute (Befehl der Palette und Eintrag im Untermenü „Build“) zeigt den modalen Dialog und lässt ihn die
///   gespeicherten Lücken lesen.
/// - CompareFinished nach jedem Abgleich: eine Zeile in der Meldungsansicht, wenn der Bau Lücken hat; ein offener
///   Dialog liest neu.
/// - Der Minimalfall öffnet sich über dem Dialog, nicht im Rückruf des Servers, sondern danach im Hauptthread.
/// Die Dienste reicht die Shell als TAtlasRuleGapServices herein und nimmt sie beim Abmelden zurück (Regel 3). Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Build.RuleGaps.Hosting.Service;

interface

uses
  Atlas.IDE.Build.RuleGaps.Contract,
  Atlas.IDE.Build.RuleGaps.Hosting.CaseDialog,
  Atlas.IDE.Build.RuleGaps.Hosting.Dialog;

type
  TAtlasIdeRuleGaps = class
  private class var
    FServices: TAtlasRuleGapServices;
    FInstalled: Boolean;
    /// <summary>Offener Dialog; nil ohne.</summary>
    FDialog: TAtlasRuleGapDialog;
    /// <summary>Offener Minimalfall über FDialog; nil ohne.</summary>
    FCaseDialog: TAtlasRuleGapCaseDialog;
  private
    /// <summary>Zeigt den Fall nach dem Rückruf des Servers, wenn der Dialog dann noch offen ist.</summary>
    class procedure QueueCase(const AGroup: TAtlasRuleGapGroup; const ACase: TAtlasRuleGapCase); static;
    /// <summary>Zeigt den Minimalfall modal über dem offenen Dialog.</summary>
    class procedure ShowCase(const AGroup: TAtlasRuleGapGroup; const ACase: TAtlasRuleGapCase); static;
  public
    /// <summary>Übernimmt die Dienste AServices.</summary>
    class procedure Install(const AServices: TAtlasRuleGapServices); static;
    /// <summary>Schließt offene Dialoge und vergisst die Dienste.</summary>
    class procedure Uninstall; static;
    /// <summary>Sind Dienste angemeldet?</summary>
    class function Installed: Boolean; static;
    /// <summary>Dialog „Atlas-Regellücken“ zeigen.</summary>
    class procedure Execute; static;
    /// <summary>Abgleich nach einem Bau beendet: Stand und Zahl der Lücken.</summary>
    class procedure CompareFinished(AState: TAtlasRuleGapState; AFound: Integer); static;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Build.RuleGaps.Hosting.Texts;

{ TAtlasIdeRuleGaps }

class procedure TAtlasIdeRuleGaps.Install(const AServices: TAtlasRuleGapServices);
begin
  FServices := AServices;
  FInstalled := True;
end;

class procedure TAtlasIdeRuleGaps.Uninstall;
begin
  FInstalled := False;
  FServices := Default(TAtlasRuleGapServices);
  // Von innen nach außen: Der Dialog darunter endet erst, wenn der Minimalfall zu ist.
  if FCaseDialog <> nil then
  begin
    FCaseDialog.ModalResult := mrCancel;
  end;
  if FDialog <> nil then
  begin
    FDialog.ModalResult := mrCancel;
  end;
end;

class function TAtlasIdeRuleGaps.Installed: Boolean;
begin
  Result := FInstalled;
end;

class procedure TAtlasIdeRuleGaps.Execute;
var
  mDialog: TAtlasRuleGapDialog;
begin
  if not FInstalled or (FDialog <> nil) then
  begin
    Exit;
  end;
  mDialog := TAtlasRuleGapDialog.CreateDialog(nil, FServices);
  try
    FDialog := mDialog;
    mDialog.OnCase := QueueCase;
    mDialog.Reload;
    mDialog.ShowModal;
  finally
    FDialog := nil;
    mDialog.Free;
  end;
end;

class procedure TAtlasIdeRuleGaps.QueueCase(const AGroup: TAtlasRuleGapGroup; const ACase: TAtlasRuleGapCase);
var
  mGroup: TAtlasRuleGapGroup;
  mCase: TAtlasRuleGapCase;
begin
  mGroup := AGroup;
  mCase := ACase;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
    procedure
    begin
      if FInstalled and (FDialog <> nil) then
      begin
        ShowCase(mGroup, mCase);
      end;
    end);
end;

class procedure TAtlasIdeRuleGaps.ShowCase(const AGroup: TAtlasRuleGapGroup; const ACase: TAtlasRuleGapCase);
var
  mDialog: TAtlasRuleGapCaseDialog;
begin
  mDialog := TAtlasRuleGapCaseDialog.CreateDialog(FDialog, AGroup, ACase, FServices);
  try
    FCaseDialog := mDialog;
    mDialog.ShowModal;
  finally
    FCaseDialog := nil;
    mDialog.Free;
  end;
end;

class procedure TAtlasIdeRuleGaps.CompareFinished(AState: TAtlasRuleGapState; AFound: Integer);
begin
  if not FInstalled then
  begin
    Exit;
  end;
  if (AState = TAtlasRuleGapState.Done) and (AFound > 0) and Assigned(FServices.Message) then
  begin
    FServices.Message(TAtlasRuleGapStrings.Fmt(TAtlasRuleGapTextId.Found, [AFound]));
  end;
  if FDialog <> nil then
  begin
    FDialog.Reload;
  end;
end;

end.
