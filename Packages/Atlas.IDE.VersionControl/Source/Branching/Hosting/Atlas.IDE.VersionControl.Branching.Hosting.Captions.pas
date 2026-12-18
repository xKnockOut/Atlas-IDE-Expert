/// <summary>Texte und Vorgaben von „Branch anlegen“ ohne VCL: Basen, Schritte, Externals, Ablageort, Hinweise und
/// Meldungen.</summary>
/// <remarks>
/// Texte und Vorgaben von „Branch anlegen“ (#1288–#1291) ohne VCL (#3990): Basis und Schritte in der Auswahl,
/// Wahl und Quelle je External, Ablageort aus dem Feld samt Hinweis, Hinweise zum Stand des Servers, Fortschritt
/// und Fehlermeldung. Dialog (Atlas.IDE.VersionControl.Branching.Hosting.Dialog) und Ablauf
/// (Atlas.IDE.VersionControl.Branching.Hosting.Flow) zeigen nur an, was hier entsteht.</remarks>
unit Atlas.IDE.VersionControl.Branching.Hosting.Captions;

interface

uses
  Atlas.VersionControl.Repository.Contract;

type
  TAtlasVcsBranchingCaptions = class
  public
    /// <summary>Ort aus dem Feld ("^/Kasse/branches/x" → "Kasse/branches/x"); '' wenn es nicht mit ^/ beginnt.
    /// </summary>
    class function LocationOf(const AText: string): string; static;
    /// <summary>Hinweis zum Ort: ohne erkennbares Layout bitten, ihn anzugeben; sonst muss er ein sicherer Pfad
    /// unter ^/ sein. '' wenn der Ort taugt.</summary>
    class function LocationError(const AText, ALocation: string): string; static;
    /// <summary>Text einer Basis in der Auswahl; Basen auf dem Server mit ihrem Remote.</summary>
    class function BaseCaption(const ABase: TAtlasVcsBranchBase): string; static;
    /// <summary>Zeilen für „Was passiert“: nummeriert, Serverschritte mit Zusatz.</summary>
    class function StepLines(AKind: TAtlasVcsKind; const ASteps: TArray<TAtlasVcsBranchStep>): TArray<string>;
      static;
    /// <summary>Festschreiben braucht die Revision der External-Arbeitskopie; mitverzweigen einen Ablageort
    /// (Layout im Pfad des Packages); unverändert geht immer.</summary>
    class function ExternalChoices(const AExternal: TAtlasVcsSvnExternal;
      const ASvn: TAtlasVcsSvnBranchOptions): TArray<TAtlasVcsExternalAction>; static;
    /// <summary>Text einer Wahl in der Auswahl eines Externals.</summary>
    class function ExternalCaption(const AExternal: TAtlasVcsSvnExternal;
      AAction: TAtlasVcsExternalAction): string; static;
    /// <summary>Quelle eines Externals wie in svn:externals, mit fester Revision.</summary>
    class function ExternalSource(const AExternal: TAtlasVcsSvnExternal): string; static;
    /// <summary>Keine Arbeitskopie, Werte vom Server werden noch ermittelt bzw. konnten nicht ermittelt werden,
    /// keine Basis (ABaseCount = 0); sonst ''.</summary>
    class function InfoText(const AFacts: TAtlasVcsBranchFacts; ABaseCount: Integer): string; static;
    /// <summary>Vorgewählte Basis nach den Git- bzw. SVN-Vorgaben; ohne Basis der aktuelle Stand.</summary>
    class function PreferredBase(const AFacts: TAtlasVcsBranchFacts; const AGit: TAtlasVcsGitBranchOptions;
      ASvnSource: TAtlasVcsSvnSource): TAtlasVcsBranchBaseKind; static;
    /// <summary>Ort für AName als "^/…"; '' ohne Namen oder ohne erkennbares Layout.</summary>
    class function SuggestedLocation(const AFacts: TAtlasVcsBranchFacts; const ASvn: TAtlasVcsSvnBranchOptions;
      const AName: string): string; static;
    /// <summary>Ordner fürs Auschecken für AName; '' ohne Namen.</summary>
    class function SuggestedFolder(const AFacts: TAtlasVcsBranchFacts; const ASvn: TAtlasVcsSvnBranchOptions;
      const AName: string): string; static;
    /// <summary>Zustand des Servers in Worten wie auf der Seite Versionsverwaltung (#1287).</summary>
    class function ServerState(AOutcome: TAtlasVcsOutcome): string; static;
    /// <summary>Zeile für die Meldungsansicht vor Schritt AIndex (ab 0) von ACount.</summary>
    class function ProgressText(AKind: TAtlasVcsKind; AIndex, ACount: Integer;
      const AStep: TAtlasVcsBranchStep): string; static;
    /// <summary>Meldung nach einem Fehler: Schritt, Grund und schon auf dem Server Ausgeführtes.</summary>
    class function FailureText(AKind: TAtlasVcsKind; const ASteps: TArray<TAtlasVcsBranchStep>;
      const ARun: TAtlasVcsBranchRun): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.BranchPlan,
  Atlas.IDE.VersionControl.Branching.Hosting.Texts;

const
  cRepositoryRoot = '^/';

{ TAtlasVcsBranchingCaptions }

class function TAtlasVcsBranchingCaptions.LocationOf(const AText: string): string;
begin
  Result := Trim(AText);
  if Copy(Result, 1, Length(cRepositoryRoot)) <> cRepositoryRoot then
  begin
    Exit('');
  end;
  Result := Copy(Result, Length(cRepositoryRoot) + 1, MaxInt);
  while (Result <> '') and (Result[Length(Result)] = '/') do
  begin
    Delete(Result, Length(Result), 1);
  end;
end;

class function TAtlasVcsBranchingCaptions.LocationError(const AText, ALocation: string): string;
begin
  if Trim(AText) = '' then
  begin
    Result := TAtlasVcsBranchingTexts.Text(TAtlasVcsBranchingTextId.VcsBranchLocationMissing);
  end
  else if not TAtlasVcsBranchPlan.SafeName(ALocation) then
  begin
    Result := TAtlasVcsBranchingTexts.Text(TAtlasVcsBranchingTextId.VcsBranchLocationInvalid);
  end
  else
  begin
    Result := '';
  end;
end;

class function TAtlasVcsBranchingCaptions.BaseCaption(const ABase: TAtlasVcsBranchBase): string;
begin
  case ABase.Kind of
    TAtlasVcsBranchBaseKind.RemoteMain:
      Result := TAtlasVcsBranchingTexts.Fmt(TAtlasVcsBranchingTextId.VcsBranchBaseRemote, [ABase.RemoteName,
        ABase.Name]);
    TAtlasVcsBranchBaseKind.LocalMain:
      Result := TAtlasVcsBranchingTexts.Fmt(TAtlasVcsBranchingTextId.VcsBranchBaseLocal, [ABase.Name]);
    TAtlasVcsBranchBaseKind.Head:
      if ABase.Revision = '' then
      begin
        Result := TAtlasVcsBranchingTexts.Fmt(TAtlasVcsBranchingTextId.VcsBranchBaseHead, [ABase.Name]);
      end
      else
      begin
        Result := TAtlasVcsBranchingTexts.Fmt(TAtlasVcsBranchingTextId.VcsBranchBaseHeadRevision, [ABase.Name,
          ABase.Revision]);
      end;
    TAtlasVcsBranchBaseKind.WorkingCopy:
      Result := TAtlasVcsBranchingTexts.Fmt(TAtlasVcsBranchingTextId.VcsBranchBaseWorkingCopy, [ABase.Name,
        ABase.Revision]);
  else
    if ABase.Name = '' then
    begin
      Result := TAtlasVcsBranchingTexts.Text(TAtlasVcsBranchingTextId.VcsBranchBaseDetached);
    end
    else
    begin
      Result := TAtlasVcsBranchingTexts.Fmt(TAtlasVcsBranchingTextId.VcsBranchBaseCurrent, [ABase.Name]);
    end;
  end;
end;

class function TAtlasVcsBranchingCaptions.StepLines(AKind: TAtlasVcsKind;
  const ASteps: TArray<TAtlasVcsBranchStep>): TArray<string>;
var
  mIndex: Integer;
  mLine: string;
begin
  Result := nil;
  for mIndex := 0 to High(ASteps) do
  begin
    mLine := Format('%d. %s', [mIndex + 1, TAtlasVcsBranchPlan.StepText(AKind, ASteps[mIndex])]);
    if ASteps[mIndex].ChangesServer then
    begin
      mLine := mLine + '   ' + TAtlasVcsBranchingTexts.Text(TAtlasVcsBranchingTextId.VcsBranchOnServer);
    end;
    Result := Result + [mLine];
  end;
end;

class function TAtlasVcsBranchingCaptions.ExternalChoices(const AExternal: TAtlasVcsSvnExternal;
  const ASvn: TAtlasVcsSvnBranchOptions): TArray<TAtlasVcsExternalAction>;
var
  mAction: TAtlasVcsExternalAction;
  mPath: string;
begin
  Result := nil;
  for mAction in [TAtlasVcsExternalAction.Pin, TAtlasVcsExternalAction.Keep, TAtlasVcsExternalAction.Branch] do
  begin
    if ((mAction = TAtlasVcsExternalAction.Pin) and (AExternal.WorkingRevision <> '')) or
      (mAction = TAtlasVcsExternalAction.Keep) or ((mAction = TAtlasVcsExternalAction.Branch) and
      TAtlasVcsBranchPlan.ExternalLocation(AExternal, ASvn, 'x', mPath)) then
    begin
      Result := Result + [mAction];
    end;
  end;
end;

class function TAtlasVcsBranchingCaptions.ExternalCaption(const AExternal: TAtlasVcsSvnExternal;
  AAction: TAtlasVcsExternalAction): string;
begin
  case AAction of
    TAtlasVcsExternalAction.Pin:
      Result := TAtlasVcsBranchingTexts.Fmt(TAtlasVcsBranchingTextId.VcsBranchExternalPin,
        [TAtlasVcsBranchPlan.ExternalRevision(AExternal)]);
    TAtlasVcsExternalAction.Branch:
      Result := TAtlasVcsBranchingTexts.Text(TAtlasVcsBranchingTextId.VcsBranchExternalBranch);
  else
    Result := TAtlasVcsBranchingTexts.Text(TAtlasVcsBranchingTextId.VcsBranchExternalKeep);
  end;
end;

class function TAtlasVcsBranchingCaptions.ExternalSource(const AExternal: TAtlasVcsSvnExternal): string;
begin
  if AExternal.Source <> '' then
  begin
    Result := cRepositoryRoot + AExternal.Source;
  end
  else
  begin
    Result := AExternal.FullUrl;
  end;
  if AExternal.Revision <> '' then
  begin
    Result := Result + ' -r ' + AExternal.Revision;
  end;
end;

class function TAtlasVcsBranchingCaptions.InfoText(const AFacts: TAtlasVcsBranchFacts; ABaseCount: Integer): string;
begin
  Result := '';
  if AFacts.Outcome <> TAtlasVcsOutcome.Ok then
  begin
    Result := TAtlasVcsBranchingTexts.Fmt(TAtlasVcsBranchingTextId.VcsBranchNoWorkingCopy, [AtlasVcsOutcomeName(
      AFacts.Outcome)]);
  end
  else if AFacts.NeedsServer then
  begin
    Result := TAtlasVcsBranchingTexts.Text(TAtlasVcsBranchingTextId.VcsBranchLoading);
  end
  else if AFacts.ServerChecked and (AFacts.ServerOutcome <> TAtlasVcsOutcome.Ok) then
  begin
    Result := TAtlasVcsBranchingTexts.Fmt(TAtlasVcsBranchingTextId.VcsBranchHeadUnknown, [AtlasVcsOutcomeName(
      AFacts.ServerOutcome)]);
  end
  else if ABaseCount = 0 then
  begin
    Result := TAtlasVcsBranchingTexts.Text(TAtlasVcsBranchingTextId.VcsBranchNoBase);
  end;
end;

class function TAtlasVcsBranchingCaptions.PreferredBase(const AFacts: TAtlasVcsBranchFacts;
  const AGit: TAtlasVcsGitBranchOptions; ASvnSource: TAtlasVcsSvnSource): TAtlasVcsBranchBaseKind;
var
  mBase: TAtlasVcsBranchBase;
  mFound: Boolean;
begin
  Result := TAtlasVcsBranchBaseKind.Current;
  if AFacts.Kind = TAtlasVcsKind.Git then
  begin
    mFound := TAtlasVcsBranchPlan.DefaultBase(AFacts, AGit, mBase);
  end
  else
  begin
    mFound := TAtlasVcsBranchPlan.DefaultBase(AFacts, ASvnSource, mBase);
  end;
  if mFound then
  begin
    Result := mBase.Kind;
  end;
end;

class function TAtlasVcsBranchingCaptions.SuggestedLocation(const AFacts: TAtlasVcsBranchFacts;
  const ASvn: TAtlasVcsSvnBranchOptions; const AName: string): string;
var
  mPath: string;
begin
  Result := '';
  if (AName <> '') and TAtlasVcsBranchPlan.SvnLocation(AFacts, ASvn, AName, mPath) then
  begin
    Result := cRepositoryRoot + mPath;
  end;
end;

class function TAtlasVcsBranchingCaptions.SuggestedFolder(const AFacts: TAtlasVcsBranchFacts;
  const ASvn: TAtlasVcsSvnBranchOptions; const AName: string): string;
begin
  Result := '';
  if AName <> '' then
  begin
    Result := TAtlasVcsBranchPlan.SvnCheckoutFolder(AFacts, ASvn, AName);
  end;
end;

class function TAtlasVcsBranchingCaptions.ServerState(AOutcome: TAtlasVcsOutcome): string;
begin
  case AOutcome of
    TAtlasVcsOutcome.LoginNeeded:
      Result := TAtlasVcsBranchingTexts.Text(TAtlasVcsBranchingTextId.SettingsVcsServerLoginNeeded);
    TAtlasVcsOutcome.ToolMissing:
      Result := TAtlasVcsBranchingTexts.Text(TAtlasVcsBranchingTextId.SettingsVcsServerToolMissing);
  else
    Result := TAtlasVcsBranchingTexts.Text(TAtlasVcsBranchingTextId.SettingsVcsServerUnreachable);
  end;
end;

class function TAtlasVcsBranchingCaptions.ProgressText(AKind: TAtlasVcsKind; AIndex, ACount: Integer;
  const AStep: TAtlasVcsBranchStep): string;
begin
  Result := TAtlasVcsBranchingTexts.Fmt(TAtlasVcsBranchingTextId.VcsBranchProgress, [AIndex + 1, ACount,
    TAtlasVcsBranchPlan.StepText(AKind, AStep)]);
end;

class function TAtlasVcsBranchingCaptions.FailureText(AKind: TAtlasVcsKind;
  const ASteps: TArray<TAtlasVcsBranchStep>; const ARun: TAtlasVcsBranchRun): string;
var
  mDone: TArray<TAtlasVcsBranchStep>;
  mTexts: TArray<string>;
  mIndex: Integer;
begin
  if (ARun.Failed >= 0) and (ARun.Failed <= High(ASteps)) then
  begin
    Result := TAtlasVcsBranchingTexts.Fmt(TAtlasVcsBranchingTextId.VcsBranchStepFailed, [ARun.Failed + 1,
      TAtlasVcsBranchPlan.StepText(AKind, ASteps[ARun.Failed]), AtlasVcsOutcomeName(ARun.Outcome)]);
  end
  else
  begin
    Result := TAtlasVcsBranchingTexts.Fmt(TAtlasVcsBranchingTextId.VcsBranchFailed, [AtlasVcsOutcomeName(
      ARun.Outcome)]);
  end;
  mDone := TAtlasVcsBranchPlan.ServerStepsDone(ASteps, ARun.Done);
  if Length(mDone) = 0 then
  begin
    Exit;
  end;
  SetLength(mTexts, Length(mDone));
  for mIndex := 0 to High(mDone) do
  begin
    mTexts[mIndex] := TAtlasVcsBranchPlan.StepText(AKind, mDone[mIndex]);
  end;
  Result := Result + ' ' + TAtlasVcsBranchingTexts.Fmt(TAtlasVcsBranchingTextId.VcsBranchServerDone,
    [string.Join('; ', mTexts)]);
end;

end.
