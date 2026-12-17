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
  Atlas.IDE.Build.RuntimeFiles.Contract;

type
  TAtlasIdeRuntimeFiles = class
  private class var
    FServices: TAtlasRuntimeFilesServices;
    FInstalled: Boolean;
    /// <summary>Nummer der letzten Anfrage; ältere Antworten fallen weg.</summary>
    FRequest: Integer;
    /// <summary>Ein Aufruf vom Holen bis zum Schließen; ein zweiter solange tut nichts.</summary>
    FBusy: Boolean;
  private
    /// <summary>Fragt den Server nach den Laufzeitdateien für Projekt, Konfiguration und Plattform; mit AShowDialog
    /// zeigt die Antwort den Dialog.</summary>
    class procedure Ask(const AProject, AConfig, APlatform: string; AShowDialog: Boolean); static;
    /// <summary>Übernimmt die Antwort zur Anfrage ARequest, wenn sie noch gilt: zeigt den Dialog oder meldet in einer
    /// Zeile, was fehlt.</summary>
    class procedure AnswerArrived(ARequest: Integer; AShowDialog: Boolean; const AAnswer: string); static;
    /// <summary>Zeigt den modalen Dialog mit dem Bericht AReport.</summary>
    class procedure ShowDialog(const AReport: TAtlasRuntimeReport); static;
    /// <summary>Kopiert die Dateien aus AReport neben die exe, die dort noch nicht liegen, nach Rückfrage; gibt den
    /// Ergebnistext zurück.</summary>
    class function CopyNextToExe(const AReport: TAtlasRuntimeReport): string; static;
    /// <summary>Beendet den Lauf und meldet AText, wenn er nicht leer ist.</summary>
    class procedure Finish(const AText: string); static;
  public
    /// <summary>Übernimmt die Dienste AServices.</summary>
    class procedure Install(const AServices: TAtlasRuntimeFilesServices); static;
    /// <summary>Vergisst die Dienste; offene Antworten bleiben wirkungslos.</summary>
    class procedure Uninstall; static;
    /// <summary>Laufzeitdateien des aktiven Projekts ermitteln und den Dialog zeigen.</summary>
    class procedure Execute; static;
    /// <summary>Nach einem erfolgreichen Build von AProject: Laufzeitdateien ermitteln und eine Zeile melden.
    /// </summary>
    class procedure AfterRelease(const AProject, AConfig, APlatform: string); static;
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

{ TAtlasIdeRuntimeFiles }

class procedure TAtlasIdeRuntimeFiles.Install(const AServices: TAtlasRuntimeFilesServices);
begin
  FServices := AServices;
  FInstalled := True;
  FBusy := False;
end;

class procedure TAtlasIdeRuntimeFiles.Uninstall;
begin
  FInstalled := False;
  FServices := Default(TAtlasRuntimeFilesServices);
  // Spätere Antworten gehören keinem Aufruf mehr.
  Inc(FRequest);
  FBusy := False;
end;

class procedure TAtlasIdeRuntimeFiles.Finish(const AText: string);
begin
  FBusy := False;
  // Ohne Meldungsansicht (Abbau läuft: Uninstall leert die Dienste) bleibt die Meldung still.
  if (AText <> '') and Assigned(FServices.Message) then
  begin
    FServices.Message(AText);
  end;
end;

class procedure TAtlasIdeRuntimeFiles.Execute;
var
  mProject, mConfig, mPlatform: string;
begin
  if not FInstalled or FBusy then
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

class procedure TAtlasIdeRuntimeFiles.AfterRelease(const AProject, AConfig, APlatform: string);
begin
  if FInstalled and not FBusy and (AProject <> '') then
  begin
    Ask(AProject, AConfig, APlatform, False);
  end;
end;

class procedure TAtlasIdeRuntimeFiles.Ask(const AProject, AConfig, APlatform: string; AShowDialog: Boolean);
var
  mRequest: Integer;
begin
  Inc(FRequest);
  mRequest := FRequest;
  FBusy := True;
  if not (Assigned(FServices.Run) and Assigned(FServices.Logic.Arguments) and Assigned(FServices.Logic.Read) and
    FServices.Run(cCommand, FServices.Logic.Arguments(AProject, AConfig, APlatform), cTimeoutMs,
      procedure(AAnswer: string)
      begin
        AnswerArrived(mRequest, AShowDialog, AAnswer);
      end)) then
  begin
    Finish(TAtlasRuntimeFilesStrings.Text(TAtlasRuntimeFilesTextId.NoServer));
  end;
end;

class procedure TAtlasIdeRuntimeFiles.AnswerArrived(ARequest: Integer; AShowDialog: Boolean; const AAnswer: string);
var
  mReport: TAtlasRuntimeReport;
  mMissing, mInstallation: Integer;
begin
  if not FInstalled or (ARequest <> FRequest) then
  begin
    Exit;
  end;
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
  TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
    procedure
    begin
      if FInstalled and (ARequest = FRequest) then
      begin
        ShowDialog(mReport);
      end
      else
      begin
        FBusy := False;
      end;
    end);
end;

class function TAtlasIdeRuntimeFiles.CopyNextToExe(const AReport: TAtlasRuntimeReport): string;
var
  mCopies: TArray<TAtlasRuntimeCopy>;
  mCopy: TAtlasRuntimeCopy;
  mDone: Integer;
begin
  Result := '';
  if not (FInstalled and Assigned(FServices.Copy) and Assigned(FServices.Logic.Copies)) then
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
    [Length(mCopies), AReport.ExeFolder])) then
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

class procedure TAtlasIdeRuntimeFiles.ShowDialog(const AReport: TAtlasRuntimeReport);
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
    FBusy := False;
  end;
end;

end.
