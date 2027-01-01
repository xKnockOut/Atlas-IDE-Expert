/// <summary>„Bedingte Symbole …“ in der IDE: Bericht vom Server im Hintergrund holen und im modalen Dialog
/// zeigen.</summary>
/// <remarks>
/// „Bedingte Symbole …“ (#572) in der IDE:
/// - Execute (Befehl der Palette und Eintrag im Untermenü „Build“): die aktive Projektdatei bestimmen, den Server über
///   atlas.server.conditionalSymbols im Hintergrund den Bericht bilden lassen und danach den modalen Dialog
///   (Atlas.IDE.Build.ConditionalSymbols.Hosting.Dialog) zeigen.
/// - „Aktualisieren“ im Dialog holt den Bericht neu und setzt ihn in den offenen Dialog; ein Aufruf nach dem Schließen
///   oder eine neuere Anfrage macht eine Antwort wirkungslos.
/// - Den Sprung zu einer Stelle reicht die Shell als TAtlasConditionalServices herein; die Shell nimmt ihn beim
///   Abmelden zurück (Regel 3).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.ConditionalSymbols.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Dialogs.Contract,
  Atlas.Plugin.Dialogs.Flow,
  Atlas.IDE.Build.ConditionalSymbols.Contract,
  Atlas.IDE.Build.ConditionalSymbols.Hosting.Texts,
  Atlas.IDE.Build.ConditionalSymbols.Hosting.Dialog;

type
  /// <summary>Umsetzung mit den Diensten der Shell; gilt von Create bis Close.</summary>
  TAtlasConditionalSymbolsService = class(TAtlasDialogFlow, IAtlasDialogCommand)
  private
    FServices: TAtlasConditionalServices;
    /// <summary>Der offene Dialog; nil außerhalb von ShowDialog.</summary>
    FDialog: TAtlasConditionalDialog;
    /// <summary>Beendet die Anfrage und meldet den Grund AReason.</summary>
    procedure Fail(AReason: TAtlasConditionalTextId);
    /// <summary>Fragt den Server nach dem Bericht für AProject; ADone erhält ihn. False, wenn ein Dienst fehlt oder der
    /// Befehl nicht startet.</summary>
    function Fetch(const AProject: string; const ADone: TProc<TAtlasConditionalReport>): Boolean;
    /// <summary>Übernimmt den Bericht zur noch gültigen Anfrage ARequest: Fehler melden oder den Dialog
    /// zeigen.</summary>
    procedure ReportArrived(ARequest: Integer; const AProject: string;
      const AReport: TAtlasConditionalReport);
    /// <summary>Zeigt den modalen Dialog mit dem Bericht AReport.</summary>
    procedure ShowDialog(const AProject: string; const AReport: TAtlasConditionalReport);
    /// <summary>Holt den Bericht für AProject neu und setzt ihn in den offenen Dialog.</summary>
    procedure Reload(const AProject: string);
    /// <summary>Setzt den neuen Bericht in den offenen Dialog; eine unlesbare Antwort (leerer
    /// Bericht) zeigt er als Fehler.</summary>
    procedure Reloaded(const AReport: TAtlasConditionalReport);
  protected
    /// <inheritdoc/>
    procedure Forget; override;
  public
    /// <summary>Dienst mit den Diensten AServices der Shell.</summary>
    constructor Create(const AServices: TAtlasConditionalServices);
    /// <summary>Bericht des aktiven Projekts holen und den Dialog zeigen.</summary>
    procedure Execute;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread;

const
  cCommand = 'atlas.server.conditionalSymbols';
  /// <summary>Wartezeit auf die Antwort: Der Server liest alle Dateien des Projekts; die Grenze gilt nur einer
  /// hängenden Verbindung.</summary>
  cTimeoutMs = 120000;

{ TAtlasConditionalSymbolsService }

constructor TAtlasConditionalSymbolsService.Create(const AServices: TAtlasConditionalServices);
begin
  inherited Create;
  FServices := AServices;
end;

procedure TAtlasConditionalSymbolsService.Forget;
begin
  FServices := Default(TAtlasConditionalServices);
  FDialog := nil;
end;

procedure TAtlasConditionalSymbolsService.Fail(AReason: TAtlasConditionalTextId);
begin
  Busy := False;
  // Ohne Meldungsansicht (Abbau läuft: Close leert die Dienste) bleibt die Meldung still.
  if Assigned(FServices.Message) then
  begin
    FServices.Message(TAtlasConditionalStrings.Text(AReason));
  end;
end;

function TAtlasConditionalSymbolsService.Fetch(const AProject: string;
  const ADone: TProc<TAtlasConditionalReport>): Boolean;
var
  mLogic: IAtlasConditionalLogic;
begin
  // Für den Rückruf festhalten: Kommt die Antwort erst nach Close, sind die Dienste schon leer.
  mLogic := FServices.Logic;
  Result := Assigned(FServices.Run) and (mLogic <> nil) and
    FServices.Run(cCommand, mLogic.Arguments(AProject), cTimeoutMs,
      procedure(AAnswer: string)
      var
        mReport: TAtlasConditionalReport;
      begin
        // Eine unlesbare Antwort kommt als leerer Bericht ohne Projekt.
        if not mLogic.Read(AAnswer, mReport) then
        begin
          mReport := Default(TAtlasConditionalReport);
        end;
        ADone(mReport);
      end);
end;

procedure TAtlasConditionalSymbolsService.Execute;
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
    Fail(TAtlasConditionalTextId.NoProject);
    Exit;
  end;
  mRequest := NewRequest;
  mSelf := Self;
  Busy := True;
  if not Fetch(mProject,
    procedure(AReport: TAtlasConditionalReport)
    begin
      if mSelf.IsCurrent(mRequest) then
      begin
        ReportArrived(mRequest, mProject, AReport);
      end;
    end) then
  begin
    Fail(TAtlasConditionalTextId.NoServer);
  end;
end;

procedure TAtlasConditionalSymbolsService.ReportArrived(ARequest: Integer; const AProject: string;
  const AReport: TAtlasConditionalReport);
var
  mSelf: IAtlasDialogFlow;
begin
  if AReport.Project = '' then
  begin
    Fail(TAtlasConditionalTextId.NoAnswer);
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

procedure TAtlasConditionalSymbolsService.Reload(const AProject: string);
var
  mSelf: IAtlasDialogFlow;
  mRequest: Integer;
begin
  mRequest := NewRequest;
  mSelf := Self;
  if not Fetch(AProject,
    procedure(AReport: TAtlasConditionalReport)
    begin
      if mSelf.IsCurrent(mRequest) then
      begin
        Reloaded(AReport);
      end;
    end) and (FDialog <> nil) then
  begin
    FDialog.ShowError(TAtlasConditionalStrings.Text(TAtlasConditionalTextId.NoServer));
  end;
end;

procedure TAtlasConditionalSymbolsService.Reloaded(const AReport: TAtlasConditionalReport);
begin
  if FDialog = nil then
  begin
    Exit;
  end;
  if AReport.Project = '' then
  begin
    FDialog.ShowError(TAtlasConditionalStrings.Text(TAtlasConditionalTextId.NoAnswer));
    Exit;
  end;
  FDialog.SetReport(AReport);
end;

procedure TAtlasConditionalSymbolsService.ShowDialog(const AProject: string; const AReport: TAtlasConditionalReport);
var
  mHooks: TAtlasConditionalDialogHooks;
  mDialog: TAtlasConditionalDialog;
begin
  mHooks := Default(TAtlasConditionalDialogHooks);
  mHooks.Open := FServices.Open;
  mHooks.Reload :=
    procedure
    begin
      Reload(AProject);
    end;
  mDialog := TAtlasConditionalDialog.CreateDialog(nil, AProject, AReport, mHooks);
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
