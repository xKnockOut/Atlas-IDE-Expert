/// <summary>„Laufzeitdateien ermitteln“ in der IDE: Dateien vom Server ermitteln lassen, Dialog auf Befehl, eine
/// Meldung nach dem Release-Build.</summary>
/// <remarks>
/// „Laufzeitdateien ermitteln“ (#573) in der IDE:
/// - Execute (Befehl der Palette und Eintrag im Untermenü „Build“): aktives Projekt mit Konfiguration und Plattform
///   bestimmen, den Server über atlas.server.runtimeFiles im Hintergrund die Dateien ermitteln lassen und danach den
///   modalen Dialog (Atlas.IDE.Build.RuntimeFiles.Hosting.Dialog) zeigen.
/// - „Neben die exe kopieren“ fragt nach, kopiert nur Dateien, die dort noch nicht liegen, und nie Systemdateien.
/// - AfterRelease (nach einem erfolgreichen Release-Build, build.runtimeFilesAfterRelease): derselbe Lauf, aber nur
///   eine Zeile in der Meldungsansicht, kein Dialog.
/// - Eine Antwort nach dem Abmelden oder einer neueren Anfrage fällt weg. Dienste reicht die Shell herein und nimmt
///   sie beim Abmelden zurück (Regel 3). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.RuntimeFiles.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Dialogs.Contract,
  Atlas.Plugin.Dialogs.Flow,
  Atlas.IDE.Build.RuntimeFiles.Contract;

type
  /// <summary>„Laufzeitdateien ermitteln“ als Befehl und nach dem Release-Build.</summary>
  IAtlasRuntimeFilesService = interface(IAtlasDialogCommand)
    ['{0B6D3E57-94A1-4C2F-8D70-E1F5A2C38B46}']
    /// <summary>Nach einem erfolgreichen Build von AProject: Laufzeitdateien ermitteln und eine Zeile melden.
    /// </summary>
    procedure AfterRelease(const AProject, AConfig, APlatform: string);
  end;

  /// <summary>Umsetzung mit den Diensten der Shell; gilt von Create bis Close.</summary>
  TAtlasRuntimeFilesService = class(TAtlasDialogFlow, IAtlasRuntimeFilesService)
  private
    FServices: TAtlasRuntimeFilesServices;
    /// <summary>Fragt den Server nach den Laufzeitdateien für Projekt, Konfiguration und Plattform; mit AShowDialog
    /// zeigt die Antwort den Dialog.</summary>
    procedure Ask(const AProject, AConfig, APlatform: string; AShowDialog: Boolean);
    /// <summary>Übernimmt die Antwort zur noch gültigen Anfrage ARequest: zeigt den Dialog oder meldet in einer
    /// Zeile, was fehlt.</summary>
    procedure AnswerArrived(ARequest: Integer; AShowDialog: Boolean; const AAnswer: string);
    /// <summary>Zeigt den modalen Dialog mit dem Bericht AReport.</summary>
    procedure ShowDialog(const AReport: TAtlasRuntimeReport);
    /// <summary>Kopiert die Dateien aus AReport neben die exe, die dort noch nicht liegen, nach Rückfrage; gibt den
    /// Ergebnistext zurück.</summary>
    function CopyNextToExe(const AReport: TAtlasRuntimeReport): string;
    /// <summary>Beendet den Lauf und meldet AText, wenn er nicht leer ist.</summary>
    procedure Finish(const AText: string);
  protected
    /// <inheritdoc/>
    procedure Forget; override;
  public
    /// <summary>Dienst mit den Diensten AServices der Shell.</summary>
    constructor Create(const AServices: TAtlasRuntimeFilesServices);
    /// <summary>Laufzeitdateien des aktiven Projekts ermitteln und den Dialog zeigen.</summary>
    procedure Execute;
    /// <inheritdoc/>
    procedure AfterRelease(const AProject, AConfig, APlatform: string);
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Build.RuntimeFiles.Hosting.Dialog,
  Atlas.IDE.Build.RuntimeFiles.Hosting.Texts;

const
  cCommand = 'atlas.server.runtimeFiles';
  /// <summary>Der Server liest die Projektdatei und die Packages; das geht in Sekunden. Die Grenze gilt nur einer
  /// hängenden Verbindung.</summary>
  cTimeoutMs = 60000;

{ TAtlasRuntimeFilesService }

constructor TAtlasRuntimeFilesService.Create(const AServices: TAtlasRuntimeFilesServices);
begin
  inherited Create;
  FServices := AServices;
end;

procedure TAtlasRuntimeFilesService.Forget;
begin
  FServices := Default(TAtlasRuntimeFilesServices);
end;

procedure TAtlasRuntimeFilesService.Finish(const AText: string);
begin
  Busy := False;
  // Ohne Meldungsansicht (Abbau läuft: Close leert die Dienste) bleibt die Meldung still.
  if (AText <> '') and Assigned(FServices.Message) then
  begin
    FServices.Message(AText);
  end;
end;

procedure TAtlasRuntimeFilesService.Execute;
var
  mProject, mConfig, mPlatform: string;
begin
  if not Ready then
  begin
    Exit;
  end;
  mProject := '';
  if Assigned(FServices.Target) then
  begin
    FServices.Target(mProject, mConfig, mPlatform);
  end;
  if mProject = '' then
  begin
    Finish(TAtlasRuntimeFilesStrings.Text(TAtlasRuntimeFilesTextId.NoProject));
    Exit;
  end;
  Ask(mProject, mConfig, mPlatform, True);
end;

procedure TAtlasRuntimeFilesService.AfterRelease(const AProject, AConfig, APlatform: string);
begin
  if Ready and (AProject <> '') then
  begin
    Ask(AProject, AConfig, APlatform, False);
  end;
end;

procedure TAtlasRuntimeFilesService.Ask(const AProject, AConfig, APlatform: string; AShowDialog: Boolean);
var
  mSelf: IAtlasDialogFlow;
  mRequest: Integer;
begin
  mRequest := NewRequest;
  mSelf := Self;
  Busy := True;
  if not (Assigned(FServices.Run) and (FServices.Logic <> nil) and
    FServices.Run(cCommand, FServices.Logic.Arguments(AProject, AConfig, APlatform), cTimeoutMs,
      procedure(AAnswer: string)
      begin
        if mSelf.IsCurrent(mRequest) then
        begin
          AnswerArrived(mRequest, AShowDialog, AAnswer);
        end;
      end)) then
  begin
    Finish(TAtlasRuntimeFilesStrings.Text(TAtlasRuntimeFilesTextId.NoServer));
  end;
end;

procedure TAtlasRuntimeFilesService.AnswerArrived(ARequest: Integer; AShowDialog: Boolean; const AAnswer: string);
var
  mSelf: IAtlasDialogFlow;
  mReport: TAtlasRuntimeReport;
  mMissing, mInstallation: Integer;
begin
  if not FServices.Logic.Read(AAnswer, mReport) then
  begin
    Finish(TAtlasRuntimeFilesStrings.Text(TAtlasRuntimeFilesTextId.NoAnswer));
    Exit;
  end;
  if not AShowDialog then
  begin
    FServices.Logic.Counts(mReport, mMissing, mInstallation);
    if mMissing + mInstallation = 0 then
    begin
      Finish(TAtlasRuntimeFilesStrings.Text(TAtlasRuntimeFilesTextId.AfterReleaseOk));
    end
    else
    begin
      Finish(TAtlasRuntimeFilesStrings.Fmt(TAtlasRuntimeFilesTextId.AfterRelease, [mMissing, mInstallation]));
    end;
    Exit;
  end;
  // Modal erst nach der Antwort: nicht im Rückruf des Servers selbst.
  mSelf := Self;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
    procedure
    begin
      if mSelf.Take(ARequest) then
      begin
        ShowDialog(mReport);
      end;
    end);
end;

function TAtlasRuntimeFilesService.CopyNextToExe(const AReport: TAtlasRuntimeReport): string;
var
  mCopies: TArray<TAtlasRuntimeCopy>;
  mCopy: TAtlasRuntimeCopy;
  mDone: Integer;
begin
  Result := '';
  if not (Assigned(FServices.Copy) and (FServices.Logic <> nil)) then
  begin
    Exit;
  end;
  mCopies := FServices.Logic.Copies(AReport, FServices.Exists);
  if Length(mCopies) = 0 then
  begin
    Result := TAtlasRuntimeFilesStrings.Text(TAtlasRuntimeFilesTextId.NothingToCopy);
    Exit;
  end;
  if not TAtlasDialog.Confirmed(nil, TAtlasRuntimeFilesStrings.Fmt(TAtlasRuntimeFilesTextId.ConfirmCopy,
    [Length(mCopies), AReport.ExeFolder])) or Closed then
  begin
    Exit;
  end;
  mDone := 0;
  for mCopy in mCopies do
  begin
    if FServices.Copy(mCopy.Source, mCopy.Destination) then
    begin
      Inc(mDone);
    end;
  end;
  if mDone = Length(mCopies) then
  begin
    Result := TAtlasRuntimeFilesStrings.Fmt(TAtlasRuntimeFilesTextId.Copied, [mDone]);
  end
  else
  begin
    Result := TAtlasRuntimeFilesStrings.Fmt(TAtlasRuntimeFilesTextId.CopyFailed, [mDone, Length(mCopies)]);
  end;
end;

procedure TAtlasRuntimeFilesService.ShowDialog(const AReport: TAtlasRuntimeReport);
var
  mDialog: TAtlasRuntimeFilesDialog;
begin
  mDialog := TAtlasRuntimeFilesDialog.CreateDialog(nil, AReport, FServices.Logic.ListText(AReport));
  try
    mDialog.OnCopyNextToExe :=
      function: string
      begin
        Result := CopyNextToExe(AReport);
      end;
    mDialog.ShowModal;
  finally
    mDialog.Free;
    Busy := False;
  end;
end;

end.
