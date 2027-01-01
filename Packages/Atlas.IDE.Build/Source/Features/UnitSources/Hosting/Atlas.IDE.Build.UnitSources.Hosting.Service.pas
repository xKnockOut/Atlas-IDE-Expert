/// <summary>„Suchpfad-Doktor …“ in der IDE: Bericht im Hintergrund holen und den Dialog zeigen.</summary>
/// <remarks>
/// „Suchpfad-Doktor …“ (#2624) in der IDE:
/// - Execute (Befehl der Palette und Eintrag im Untermenü „Build“): die aktive Projektdatei bestimmen, den Server über
///   atlas.server.unitSources im Hintergrund den Bericht bilden lassen und danach den modalen Dialog
///   (Atlas.IDE.Build.UnitSources.Hosting.Dialog) zeigen.
/// - „Aktualisieren“ im Dialog holt den Bericht neu (auch mit Units ohne Auffälligkeit) und setzt ihn in den offenen
///   Dialog; ein Aufruf nach dem Schließen oder eine neuere Anfrage macht eine Antwort wirkungslos.
/// - Ordner öffnen, Suchpfad ändern und Dateien löschen reicht die Shell als TAtlasUnitSourcesServices herein; die
///   Shell gibt den Dienst beim Abmelden frei (Regel 3).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.UnitSources.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Dialogs.Contract,
  Atlas.Plugin.Dialogs.Flow,
  Atlas.IDE.Build.UnitSources.Contract,
  Atlas.IDE.Build.UnitSources.Hosting.Dialog;

type
  /// <summary>Umsetzung mit den Diensten der Shell; gilt von Create bis Close.</summary>
  TAtlasUnitSourcesService = class(TAtlasDialogFlow, IAtlasDialogCommand)
  private
    FServices: TAtlasUnitSourcesServices;
    /// <summary>Der offene Dialog; nil außerhalb von ShowDialog.</summary>
    FDialog: TAtlasUnitSourcesDialog;
    /// <summary>Beendet die Anfrage und meldet AText.</summary>
    procedure Finish(const AText: string);
    /// <summary>Lässt den Server den Bericht für AProject bilden (AAll: auch Units ohne Auffälligkeit); ADone bekommt
    /// ihn.</summary>
    function Fetch(const AProject: string; AAll: Boolean; const ADone: TProc<TAtlasUnitSourcesReport>): Boolean;
    /// <summary>Der Bericht der Anfrage ARequest ist da: im Hauptthread den Dialog zeigen; veraltete Antworten fallen
    /// weg.</summary>
    procedure ReportArrived(ARequest: Integer; const AProject: string;
      const AReport: TAtlasUnitSourcesReport);
    /// <summary>Zeigt den modalen Dialog mit dem Bericht AReport.</summary>
    procedure ShowDialog(const AProject: string; const AReport: TAtlasUnitSourcesReport);
    /// <summary>Dienste des Dialogs aus den Diensten der Shell.</summary>
    function DialogHooks: TAtlasUnitSourcesDialogHooks;
    /// <summary>Holt den Bericht neu und setzt ihn in den offenen Dialog.</summary>
    procedure Reload(AProject: string; AAll: Boolean);
    /// <summary>Setzt den neuen Bericht in den offenen Dialog; eine unlesbare Antwort (leerer
    /// Bericht) zeigt er als Fehler.</summary>
    procedure Reloaded(const AReport: TAtlasUnitSourcesReport);
  protected
    /// <inheritdoc/>
    procedure Forget; override;
  public
    /// <summary>Dienst mit den Diensten AServices der Shell.</summary>
    constructor Create(const AServices: TAtlasUnitSourcesServices);
    /// <summary>Bericht des aktiven Projekts holen und den Dialog zeigen.</summary>
    procedure Execute;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Build.UnitSources.Hosting.Texts;

const
  cCommand = 'atlas.server.unitSources';
  /// <summary>Wartezeit auf die Antwort: Der Server liest Ordner und Dateidaten; die Grenze gilt nur einer hängenden
  /// Verbindung.</summary>
  cTimeoutMs = 60000;

{ TAtlasUnitSourcesService }

constructor TAtlasUnitSourcesService.Create(const AServices: TAtlasUnitSourcesServices);
begin
  inherited Create;
  FServices := AServices;
end;

procedure TAtlasUnitSourcesService.Forget;
begin
  FServices := Default(TAtlasUnitSourcesServices);
  FDialog := nil;
end;

procedure TAtlasUnitSourcesService.Finish(const AText: string);
begin
  Busy := False;
  // Ohne Meldungsansicht (Abbau läuft: Close leert die Dienste) bleibt die Meldung still.
  if not Assigned(FServices.Message) then
  begin
    Exit;
  end;
  FServices.Message(AText);
end;

function TAtlasUnitSourcesService.Fetch(const AProject: string; AAll: Boolean;
  const ADone: TProc<TAtlasUnitSourcesReport>): Boolean;
var
  mLogic: IAtlasUnitSourcesLogic;
begin
  // Für den Rückruf festhalten: Kommt die Antwort erst nach Close, sind die Dienste schon leer.
  mLogic := FServices.Logic;
  Result := Assigned(FServices.Run) and (mLogic <> nil) and
    FServices.Run(cCommand, mLogic.Arguments(AProject, AAll), cTimeoutMs,
      procedure(AAnswer: string)
      var
        mReport: TAtlasUnitSourcesReport;
      begin
        // Eine unlesbare Antwort kommt als leerer Bericht ohne Einträge und ohne Projekt.
        if not mLogic.Read(AAnswer, mReport) then
        begin
          mReport := Default(TAtlasUnitSourcesReport);
        end;
        ADone(mReport);
      end);
end;

procedure TAtlasUnitSourcesService.Execute;
var
  mSelf: IAtlasDialogFlow;
  mProject: string;
  mRequest: Integer;
begin
  if not Ready then
  begin
    Exit;
  end;
  mProject := '';
  if Assigned(FServices.Project) then
  begin
    mProject := FServices.Project();
  end;
  if mProject = '' then
  begin
    Finish(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.NoProject));
    Exit;
  end;
  mRequest := NewRequest;
  mSelf := Self;
  Busy := True;
  if not Fetch(mProject, False,
    procedure(AReport: TAtlasUnitSourcesReport)
    begin
      if mSelf.IsCurrent(mRequest) then
      begin
        ReportArrived(mRequest, mProject, AReport);
      end;
    end) then
  begin
    Finish(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.NoServer));
  end;
end;

procedure TAtlasUnitSourcesService.ReportArrived(ARequest: Integer; const AProject: string;
  const AReport: TAtlasUnitSourcesReport);
var
  mSelf: IAtlasDialogFlow;
begin
  if AReport.Project = '' then
  begin
    Finish(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.NoAnswer));
    Exit;
  end;
  // Modal erst nach der Antwort: nicht im Rückruf des Servers selbst.
  mSelf := Self;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
    procedure
    begin
      if mSelf.Take(ARequest) then
      begin
        ShowDialog(AProject, AReport);
      end;
    end);
end;

procedure TAtlasUnitSourcesService.Reload(AProject: string; AAll: Boolean);
var
  mSelf: IAtlasDialogFlow;
  mRequest: Integer;
begin
  mRequest := NewRequest;
  mSelf := Self;
  if not Fetch(AProject, AAll,
    procedure(AReport: TAtlasUnitSourcesReport)
    begin
      if mSelf.IsCurrent(mRequest) then
      begin
        Reloaded(AReport);
      end;
    end) and (FDialog <> nil) then
  begin
    FDialog.ShowError(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.NoServer));
  end;
end;

procedure TAtlasUnitSourcesService.Reloaded(const AReport: TAtlasUnitSourcesReport);
begin
  if FDialog = nil then
  begin
    Exit;
  end;
  if AReport.Project = '' then
  begin
    FDialog.ShowError(TAtlasUnitSourcesStrings.Text(TAtlasUnitSourcesTextId.NoAnswer));
    Exit;
  end;
  FDialog.SetReport(AReport);
end;

function TAtlasUnitSourcesService.DialogHooks: TAtlasUnitSourcesDialogHooks;
begin
  Result := Default(TAtlasUnitSourcesDialogHooks);
  Result.OpenFolder := FServices.OpenFolder;
  Result.ChangePath := FServices.ChangePath;
  Result.DeleteFile := FServices.DeleteFile;
  Result.Confirm := FServices.Confirm;
end;

procedure TAtlasUnitSourcesService.ShowDialog(const AProject: string; const AReport: TAtlasUnitSourcesReport);
var
  mHooks: TAtlasUnitSourcesDialogHooks;
  mDialog: TAtlasUnitSourcesDialog;
begin
  mHooks := DialogHooks;
  mHooks.Reload :=
    procedure(AAll: Boolean)
    begin
      Reload(AProject, AAll);
    end;
  mDialog := TAtlasUnitSourcesDialog.CreateDialog(nil, AProject, AReport, mHooks);
  try
    FDialog := mDialog;
    mDialog.ShowModal;
  finally
    // Antworten auf „Aktualisieren“, die erst nach dem Schließen kommen, fallen weg.
    DropRequests;
    FDialog := nil;
    mDialog.Free;
    Busy := False;
  end;
end;

end.
