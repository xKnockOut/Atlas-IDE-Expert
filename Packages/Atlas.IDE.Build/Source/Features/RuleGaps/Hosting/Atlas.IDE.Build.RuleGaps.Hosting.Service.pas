/// <summary>„Regellücken …“ in der IDE: zeigt den Dialog, danach den Minimalfall, und meldet Lücken nach einem Bau in
/// der Meldungsansicht.</summary>
/// <remarks>
/// „Regellücken …“ (#3933) in der IDE:
/// - Execute (Befehl der Palette und Eintrag im Untermenü „Build“) zeigt den modalen Dialog und lässt ihn die
///   gespeicherten Lücken lesen.
/// - CompareFinished nach jedem Abgleich: eine Zeile in der Meldungsansicht, wenn der Bau Lücken hat; ein offener
///   Dialog liest neu.
/// - Der Minimalfall öffnet sich über dem Dialog, nicht im Rückruf des Servers, sondern danach im Hauptthread.
/// Die Dienste reicht die Shell als TAtlasRuleGapServices herein und gibt den Dienst beim Abmelden frei. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Build.RuleGaps.Hosting.Service;

interface

uses
  Atlas.Plugin.Dialogs.Contract,
  Atlas.Plugin.Dialogs.Flow,
  Atlas.IDE.Build.RuleGaps.Contract,
  Atlas.IDE.Build.RuleGaps.Hosting.CaseDialog,
  Atlas.IDE.Build.RuleGaps.Hosting.Dialog;

type
  /// <summary>„Regellücken …“ als Befehl und nach dem Abgleich eines Baus.</summary>
  IAtlasRuleGapService = interface(IAtlasDialogCommand)
    ['{F16B40D9-7A2E-4D83-B5C4-09E8371A6CF2}']
    /// <summary>Abgleich nach einem Bau beendet: Stand und Zahl der Lücken.</summary>
    procedure CompareFinished(AState: TAtlasRuleGapState; AFound: Integer);
  end;

  /// <summary>Umsetzung mit den Diensten der Shell; gilt von Create bis Close.</summary>
  TAtlasRuleGapService = class(TAtlasDialogFlow, IAtlasRuleGapService)
  private
    FServices: TAtlasRuleGapServices;
    /// <summary>Offener Dialog; nil ohne.</summary>
    FDialog: TAtlasRuleGapDialog;
    /// <summary>Offener Minimalfall über FDialog; nil ohne.</summary>
    FCaseDialog: TAtlasRuleGapCaseDialog;
    /// <summary>Zeigt den Fall nach dem Rückruf des Servers, wenn der Dialog dann noch offen ist.</summary>
    procedure QueueCase(const AGroup: TAtlasRuleGapGroup; const ACase: TAtlasRuleGapCase);
    /// <summary>Zeigt den Minimalfall modal über dem offenen Dialog.</summary>
    procedure ShowCase(const AGroup: TAtlasRuleGapGroup; const ACase: TAtlasRuleGapCase);
  protected
    /// <inheritdoc/>
    procedure Forget; override;
  public
    /// <summary>Dienst mit den Diensten AServices der Shell.</summary>
    constructor Create(const AServices: TAtlasRuleGapServices);
    /// <summary>Dialog „Atlas-Regellücken“ zeigen.</summary>
    procedure Execute;
    /// <inheritdoc/>
    procedure CompareFinished(AState: TAtlasRuleGapState; AFound: Integer);
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Build.RuleGaps.Hosting.Texts;

{ TAtlasRuleGapService }

constructor TAtlasRuleGapService.Create(const AServices: TAtlasRuleGapServices);
begin
  inherited Create;
  FServices := AServices;
end;

procedure TAtlasRuleGapService.Forget;
begin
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

procedure TAtlasRuleGapService.Execute;
var
  mKeep: IInterface;
  mDialog: TAtlasRuleGapDialog;
begin
  if Closed or (FDialog <> nil) then
  begin
    Exit;
  end;
  // Meldet sich das Modul ab, solange der Dialog offen ist, lebt das Objekt bis zum Ende dieser Methode.
  mKeep := Self;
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

procedure TAtlasRuleGapService.QueueCase(const AGroup: TAtlasRuleGapGroup; const ACase: TAtlasRuleGapCase);
var
  mSelf: IAtlasDialogFlow;
  mGroup: TAtlasRuleGapGroup;
  mCase: TAtlasRuleGapCase;
begin
  mGroup := AGroup;
  mCase := ACase;
  mSelf := Self;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
    procedure
    begin
      if not mSelf.Closed and (FDialog <> nil) then
      begin
        ShowCase(mGroup, mCase);
      end;
    end);
end;

procedure TAtlasRuleGapService.ShowCase(const AGroup: TAtlasRuleGapGroup; const ACase: TAtlasRuleGapCase);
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

procedure TAtlasRuleGapService.CompareFinished(AState: TAtlasRuleGapState; AFound: Integer);
begin
  if Closed then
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
