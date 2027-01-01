/// <summary>„Projektoptionen vergleichen …“ in der IDE: Tabelle vom Server holen, Dialog zeigen und bei Wechseln neu
/// laden.</summary>
/// <remarks>
/// „Projektoptionen vergleichen …“ (#525) in der IDE:
/// - Execute (Befehl der Palette und Eintrag im Untermenü „Build“): die Projekte der Gruppe bestimmen, die Tabelle des
///   aktiven Projekts über atlas.server.projectOptions im Hintergrund holen, danach der modale Dialog
///   (Atlas.IDE.Build.ProjectOptions.Hosting.Dialog).
/// - Wechselt der Benutzer Projekt oder Basisspalte, holt der Dialog die Tabelle neu; eine ältere Antwort nach einer
///   neueren Anfrage fällt weg, ebenso jede Antwort nach dem Schließen.
/// - Dienste (Befehl im Hintergrund, Projekte der Gruppe, Meldungen) reicht die Shell als
///   TAtlasProjectOptionsServices herein und gibt den Dienst beim Abmelden frei (Regel 3).
/// - Bearbeiten (#3875): Mit Schreibvertrag legt ShowDialog eine Sitzung an und gibt sie beim Schließen frei. Close
///   nimmt sie dem offenen Dialog weg und gibt sie frei; danach erreicht nichts mehr die Projekte der IDE.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.ProjectOptions.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Dialogs.Contract,
  Atlas.Plugin.Dialogs.Flow,
  Atlas.IDE.Build.ProjectOptions.Contract;

type
  /// <summary>Umsetzung mit den Diensten der Shell; gilt von Create bis Close.</summary>
  TAtlasProjectOptionsService = class(TAtlasDialogFlow, IAtlasDialogCommand)
  private
    FServices: TAtlasProjectOptionsServices;
    /// <summary>Der offene Dialog oder nil.</summary>
    FDialog: TObject;
    /// <summary>Bearbeitungssitzung des offenen Dialogs oder nil (ohne Schreibvertrag).</summary>
    FSession: IAtlasProjectOptionsSession;
    /// <summary>Gibt AText als Meldung aus.</summary>
    procedure Message(const AText: string);
    /// <summary>Schickt atlas.server.projectOptions für AProjects (mit AWithBase auch die Spalte „Basis“); False, wenn
    /// ein Dienst fehlt.</summary>
    function Run(const AProjects: TArray<string>; AWithBase: Boolean; const ADone: TProc<string>): Boolean;
    /// <summary>Übernimmt die erste Antwort zur noch gültigen Anfrage ARequest, und zeigt den Dialog danach im
    /// Hauptthread.</summary>
    procedure FirstArrived(ARequest: Integer; const AProjects: TArray<string>; const AAnswer: string);
    /// <summary>Zeigt den modalen Dialog für AProjects mit der Tabelle AView.</summary>
    procedure ShowDialog(const AProjects: TArray<string>; const AView: TAtlasProjectOptionsView);
    /// <summary>Lädt die Tabelle für AProjects im offenen Dialog neu.</summary>
    procedure Load(const AProjects: TArray<string>; AWithBase: Boolean);
    /// <summary>Zeigt die Antwort im offenen Dialog, eine unlesbare als Fehler.</summary>
    procedure LoadArrived(const AAnswer: string);
  protected
    /// <inheritdoc/>
    procedure Forget; override;
  public
    /// <summary>Dienst mit den Diensten AServices der Shell.</summary>
    constructor Create(const AServices: TAtlasProjectOptionsServices);
    /// <summary>Sitzung (mit Schreibvertrag) und Dialog anlegen und als offenen Dialog merken; ShowDialog zeigt ihn
    /// danach modal. Öffentlich für Tests von Close bei offenem Dialog.</summary>
    function OpenDialog(const AProjects: TArray<string>; const AView: TAtlasProjectOptionsView): TObject;
    /// <summary>Gegenstück zu OpenDialog: Dialog und Sitzung freigeben, spätere Antworten verwerfen.</summary>
    procedure CloseDialog(ADialog: TObject);
    /// <summary>Tabelle des aktiven Projekts holen und den Dialog zeigen.</summary>
    procedure Execute;
  end;

implementation

uses
  System.UITypes,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Build.ProjectOptions.Hosting.Dialog,
  Atlas.IDE.Build.ProjectOptions.Hosting.Texts;

const
  cCommand = 'atlas.server.projectOptions';
  /// <summary>Die Projektdateien liest der Server von der Platte; das geht schnell. Die Grenze gilt nur einer
  /// hängenden Verbindung.</summary>
  cTimeoutMs = 30000;

{ TAtlasProjectOptionsService }

constructor TAtlasProjectOptionsService.Create(const AServices: TAtlasProjectOptionsServices);
begin
  inherited Create;
  FServices := AServices;
end;

procedure TAtlasProjectOptionsService.Forget;
begin
  FServices := Default(TAtlasProjectOptionsServices);
  // Der offene Dialog bleibt bis zum Schließen stehen, schreibt aber nicht mehr (Regel 3).
  if FDialog <> nil then
  begin
    TAtlasProjectOptionsDialog(FDialog).DetachSession;
  end;
  FSession := nil;
  FDialog := nil;
end;

procedure TAtlasProjectOptionsService.Message(const AText: string);
var
  mSink: TProc<string>;
begin
  // Ohne Meldungsansicht (Abbau läuft: Close leert die Dienste) bleibt die Meldung still.
  mSink := FServices.Message;
  if Assigned(mSink) then
  begin
    mSink(AText);
  end;
end;

function TAtlasProjectOptionsService.Run(const AProjects: TArray<string>; AWithBase: Boolean;
  const ADone: TProc<string>): Boolean;
begin
  Result := Assigned(FServices.Run) and (FServices.Logic <> nil) and
    FServices.Run(cCommand, FServices.Logic.Arguments(AProjects, AWithBase), cTimeoutMs, ADone);
end;

procedure TAtlasProjectOptionsService.Execute;
var
  mSelf: IAtlasDialogFlow;
  mProjects: TArray<string>;
  mRequest: Integer;
begin
  if not Ready then
  begin
    Exit;
  end;
  mProjects := nil;
  if Assigned(FServices.Projects) then
  begin
    mProjects := FServices.Projects();
  end;
  if Length(mProjects) = 0 then
  begin
    Message(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.NoProject));
    Exit;
  end;
  mRequest := NewRequest;
  mSelf := Self;
  Busy := True;
  if not Run([mProjects[0]], False,
    procedure(AAnswer: string)
    begin
      if mSelf.IsCurrent(mRequest) then
      begin
        FirstArrived(mRequest, mProjects, AAnswer);
      end;
    end) then
  begin
    Busy := False;
    Message(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.NoServer));
  end;
end;

procedure TAtlasProjectOptionsService.FirstArrived(ARequest: Integer; const AProjects: TArray<string>;
  const AAnswer: string);
var
  mSelf: IAtlasDialogFlow;
  mView: TAtlasProjectOptionsView;
begin
  if not FServices.Logic.Read(AAnswer, mView) then
  begin
    Busy := False;
    Message(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.NoAnswer));
    Exit;
  end;
  // Modal erst nach der Antwort: nicht im Rückruf des Servers selbst.
  mSelf := Self;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
    procedure
    begin
      if mSelf.Take(ARequest) then
      begin
        ShowDialog(AProjects, mView);
      end;
    end);
end;

function TAtlasProjectOptionsService.OpenDialog(const AProjects: TArray<string>;
  const AView: TAtlasProjectOptionsView): TObject;
var
  mDialog: TAtlasProjectOptionsDialog;
  mLoad: TAtlasProjectOptionsLoad;
begin
  FSession := nil;
  // Ohne Schreibvertrag bleibt das Fenster nur lesend.
  if FServices.Store.Assigned and (FServices.Editing <> nil) then
  begin
    FSession := FServices.Editing.NewSession(FServices.Store);
  end;
  // Die Sitzung fällt auch weg, wenn schon das Anlegen des Dialogs scheitert.
  try
    mDialog := TAtlasProjectOptionsDialog.CreateDialog(nil, AProjects, AView, FServices.Editing, FSession);
  except
    FSession := nil;
    raise;
  end;
  mLoad := Load;
  mDialog.OnLoad := mLoad;
  FDialog := mDialog;
  Result := mDialog;
end;

procedure TAtlasProjectOptionsService.CloseDialog(ADialog: TObject);
begin
  // Antworten, die später kommen, finden keinen Dialog mehr.
  FDialog := nil;
  DropRequests;
  ADialog.Free;
  // Ungespeicherte Änderungen bleiben in der IDE (Projekt geändert); nur das Journal fällt weg.
  FSession := nil;
end;

procedure TAtlasProjectOptionsService.ShowDialog(const AProjects: TArray<string>;
  const AView: TAtlasProjectOptionsView);
var
  mDialog: TObject;
begin
  try
    mDialog := OpenDialog(AProjects, AView);
    try
      TAtlasProjectOptionsDialog(mDialog).ShowModal;
    finally
      CloseDialog(mDialog);
    end;
  finally
    Busy := False;
  end;
end;

procedure TAtlasProjectOptionsService.Load(const AProjects: TArray<string>; AWithBase: Boolean);
var
  mSelf: IAtlasDialogFlow;
  mRequest: Integer;
begin
  if FDialog = nil then
  begin
    Exit;
  end;
  mRequest := NewRequest;
  mSelf := Self;
  if not Run(AProjects, AWithBase,
    procedure(AAnswer: string)
    begin
      if mSelf.IsCurrent(mRequest) then
      begin
        LoadArrived(AAnswer);
      end;
    end) then
  begin
    TAtlasProjectOptionsDialog(FDialog).ShowError(
      TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.NoServer));
  end;
end;

procedure TAtlasProjectOptionsService.LoadArrived(const AAnswer: string);
var
  mView: TAtlasProjectOptionsView;
begin
  if FDialog = nil then
  begin
    Exit;
  end;
  if FServices.Logic.Read(AAnswer, mView) then
  begin
    TAtlasProjectOptionsDialog(FDialog).ShowView(mView);
  end
  else
  begin
    TAtlasProjectOptionsDialog(FDialog).ShowError(
      TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.NoAnswer));
  end;
end;

end.
