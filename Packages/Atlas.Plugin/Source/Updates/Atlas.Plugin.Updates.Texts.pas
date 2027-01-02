/// <summary>Texte der Update-Installation: Fehlercodes, Stand der Vorbereitung, Gründe und Ergebnis.</summary>
/// <remarks>
/// Texte der Update-Installation (#1519): Fehlercodes von AtlasUpdate.exe,
/// Stand der Vorbereitung für die Zeile „Version“ (#754, auch „wartet auf
/// Bestätigung zum Bauen“), Gründe, warum das
/// Plugin nicht selbst installiert, das Ergebnis nach dem Neustart und der Grund einer
/// gescheiterten Prüfung.</remarks>
unit Atlas.Plugin.Updates.Texts;

interface

uses
  Atlas.Text.UpdateRun,
  Atlas.Plugin.Updates.Install;

type
  TAtlasUpdateTexts = class
  public
    /// <summary>Text zu einem Fehlercode aus state.json bzw. result.json; ADetail in Klammern dahinter.</summary>
    class function ErrorText(const ACode, ADetail: string): string; static;
    /// <summary>Grund einer gescheiterten Update-Prüfung für die Anzeige: „Verbindung abgebrochen (12030)“ statt
    /// „WinHTTP 12030“, andere Gründe unverändert.</summary>
    class function CheckFailureText(const AError: string): string; static;
    /// <summary>Kurzer Stand für die Zeile „Version“; '' ohne Vorbereitung.</summary>
    class function StageText(const AStage: TUpdateStage): string; static;
    /// <summary>Grund ABlock, warum das Plugin nicht selbst installiert, als Text.</summary>
    class function BlockText(ABlock: TAtlasUpdateBlock): string; static;
    /// <summary>Meldung nach dem Einspielen (eine oder mehrere Zeilen).</summary>
    class function OutcomeText(const AOutcome: TUpdateOutcome): string; static;
    /// <summary>AText mit dem Hinweis zur Kennung AWarning aus state.json in einer eigenen Zeile; AText allein ohne
    /// oder mit unbekannter Kennung.</summary>
    class function WithWarning(const AText, AWarning: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Plugin.Updates.NetFailure,
  Atlas.Plugin.Updates.Strings;

const
  // WinHTTP-Codes mit eigenem Text (ERROR_WINHTTP_TIMEOUT, …_NAME_NOT_RESOLVED, …_CANNOT_CONNECT,
  // …_CONNECTION_ERROR, …_SECURE_FAILURE).
  cNetTimeout = 12002;
  cNetNoHost = 12007;
  cNetNoConnection = 12029;
  cNetAborted = 12030;
  cNetSecure = 12175;
  // cUnexpected steht vorletzt: Unbekannte Kennungen zeigen seinen Text.
  cCodes: array[0..21] of string = (TUpdateErrors.cManifest, TUpdateErrors.cVersionChanged, TUpdateErrors.cNoPackage,
    TUpdateErrors.cNoCompiler, TUpdateErrors.cDownload, TUpdateErrors.cHash, TUpdateErrors.cArchive,
    TUpdateErrors.cUnsigned, TUpdateErrors.cSignature, TUpdateErrors.cManifestUnsigned,
    TUpdateErrors.cManifestSignature, TUpdateErrors.cBuild, TUpdateErrors.cLocked,
    TUpdateErrors.cCopyFailed, TUpdateErrors.cRegistry, TUpdateErrors.cCancelled, TUpdateErrors.cElevation,
    TUpdateErrors.cSelection, TUpdateErrors.cSourceConfirm, TUpdateErrors.cHost, TUpdateErrors.cUnexpected,
    TAtlasUpdateInstall.cStartFailed);
  cCodeTexts: array[0..21] of TAtlasUpdatesTextId = (
    TAtlasUpdatesTextId.UpdatesErrorManifest, TAtlasUpdatesTextId.UpdatesErrorVersion,
    TAtlasUpdatesTextId.UpdatesErrorNoPackage, TAtlasUpdatesTextId.UpdatesErrorNoCompiler,
    TAtlasUpdatesTextId.UpdatesErrorDownload, TAtlasUpdatesTextId.UpdatesErrorHash,
    TAtlasUpdatesTextId.UpdatesErrorArchive, TAtlasUpdatesTextId.UpdatesErrorUnsigned,
    TAtlasUpdatesTextId.UpdatesErrorSignature, TAtlasUpdatesTextId.UpdatesErrorManifestUnsigned,
    TAtlasUpdatesTextId.UpdatesErrorManifestSignature, TAtlasUpdatesTextId.UpdatesErrorBuild,
    TAtlasUpdatesTextId.UpdatesErrorLocked, TAtlasUpdatesTextId.UpdatesErrorCopy,
    TAtlasUpdatesTextId.UpdatesErrorRegistry, TAtlasUpdatesTextId.UpdatesErrorCancelled,
    TAtlasUpdatesTextId.UpdatesErrorElevation, TAtlasUpdatesTextId.UpdatesErrorSelection,
    TAtlasUpdatesTextId.UpdatesErrorSourceConfirm, TAtlasUpdatesTextId.UpdatesErrorHost,
    TAtlasUpdatesTextId.UpdatesErrorUnexpected, TAtlasUpdatesTextId.UpdatesErrorStart);

{ TAtlasUpdateTexts }

class function TAtlasUpdateTexts.ErrorText(const ACode, ADetail: string): string;
var
  mIndex: Integer;
begin
  mIndex := IndexText(ACode, cCodes);
  if mIndex < 0 then
  begin
    mIndex := High(cCodes) - 1;
  end;
  Result := TAtlasUpdatesStrings.Text(cCodeTexts[mIndex]);
  if ADetail <> '' then
  begin
    Result := Result + ' (' + ADetail + ')';
  end;
end;

class function TAtlasUpdateTexts.CheckFailureText(const AError: string): string;
var
  mCode: Integer;
  mId: TAtlasUpdatesTextId;
begin
  mCode := TAtlasNetFailure.CodeOf(AError);
  if mCode = 0 then
  begin
    Exit(AError);
  end;
  case mCode of
    cNetTimeout:
      mId := TAtlasUpdatesTextId.UpdatesNetTimeout;
    cNetNoHost:
      mId := TAtlasUpdatesTextId.UpdatesNetNoHost;
    cNetNoConnection:
      mId := TAtlasUpdatesTextId.UpdatesNetNoConnection;
    cNetAborted:
      mId := TAtlasUpdatesTextId.UpdatesNetAborted;
    cNetSecure:
      mId := TAtlasUpdatesTextId.UpdatesNetSecure;
  else
    mId := TAtlasUpdatesTextId.UpdatesNetOther;
  end;
  Result := TAtlasUpdatesStrings.Fmt(mId, [mCode]);
end;

class function TAtlasUpdateTexts.StageText(const AStage: TUpdateStage): string;
begin
  Result := '';
  case AStage.Phase of
    TUpdatePhase.Downloading, TUpdatePhase.Verifying:
      Result := TAtlasUpdatesStrings.Fmt(TAtlasUpdatesTextId.UpdatesStagePreparing, [AStage.Progress]);
    TUpdatePhase.Building:
      Result := TAtlasUpdatesStrings.Text(TAtlasUpdatesTextId.UpdatesStageBuilding);
    TUpdatePhase.Ready:
      if AStage.AskSelection then
      begin
        Result := TAtlasUpdatesStrings.Text(TAtlasUpdatesTextId.UpdatesStageChoose);
      end
      else
      begin
        Result := TAtlasUpdatesStrings.Text(TAtlasUpdatesTextId.UpdatesStageReady);
      end;
    TUpdatePhase.Failed:
      if TAtlasUpdateInstall.AwaitsSourceConfirmation(AStage) then
      begin
        Result := TAtlasUpdatesStrings.Text(TAtlasUpdatesTextId.UpdatesStageConfirmSource);
      end
      else
      begin
        Result := TAtlasUpdatesStrings.Text(TAtlasUpdatesTextId.UpdatesStageFailed);
      end;
  end;
end;

class function TAtlasUpdateTexts.BlockText(ABlock: TAtlasUpdateBlock): string;
begin
  case ABlock of
    TAtlasUpdateBlock.GetIt:
      Result := TAtlasUpdatesStrings.Text(TAtlasUpdatesTextId.UpdatesBlockedGetIt);
    TAtlasUpdateBlock.NoUpdater:
      Result := TAtlasUpdatesStrings.Text(TAtlasUpdatesTextId.UpdatesBlockedNoUpdater);
    TAtlasUpdateBlock.NoReleaseFolder:
      Result := TAtlasUpdatesStrings.Text(TAtlasUpdatesTextId.UpdatesBlockedFolder);
  else
    Result := '';
  end;
end;

function NamesLine(AId: TAtlasUpdatesTextId; const ANames: TArray<string>): string;
begin
  Result := '';
  if Length(ANames) > 0 then
  begin
    Result := sLineBreak + TAtlasUpdatesStrings.Fmt(AId, [string.Join(', ', ANames)]);
  end;
end;

class function TAtlasUpdateTexts.OutcomeText(const AOutcome: TUpdateOutcome): string;
begin
  case AOutcome.Kind of
    TUpdateOutcomeKind.Installed:
      Result := TAtlasUpdatesStrings.Fmt(TAtlasUpdatesTextId.UpdatesOutcomeInstalled, [AOutcome.Version,
        AOutcome.Previous]) +
        NamesLine(TAtlasUpdatesTextId.UpdatesOutcomeAdded, AOutcome.Added) +
        NamesLine(TAtlasUpdatesTextId.UpdatesOutcomeRemoved, AOutcome.Removed);
    TUpdateOutcomeKind.RolledBack:
      Result := TAtlasUpdatesStrings.Fmt(TAtlasUpdatesTextId.UpdatesOutcomeRolledBack, [AOutcome.Version,
        ErrorText(AOutcome.Reason, AOutcome.Detail), AOutcome.LogFile]);
    TUpdateOutcomeKind.Cancelled:
      Result := TAtlasUpdatesStrings.Fmt(TAtlasUpdatesTextId.UpdatesOutcomeCancelled, [AOutcome.Version]);
  else
    Result := TAtlasUpdatesStrings.Fmt(TAtlasUpdatesTextId.UpdatesOutcomeFailed, [AOutcome.Version,
      ErrorText(AOutcome.Reason, AOutcome.Detail), AOutcome.LogFile]);
  end;
end;

class function TAtlasUpdateTexts.WithWarning(const AText, AWarning: string): string;
begin
  Result := AText;
  if AWarning = TUpdateErrors.cManifestUnsigned then
  begin
    Result := Result + sLineBreak + TAtlasUpdatesStrings.Text(TAtlasUpdatesTextId.UpdatesWarningManifestUnsigned);
  end;
end;

end.
