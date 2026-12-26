/// <summary>„Nur neuer Code“, IDE-Seite: Zugang der Quelle zu Dateisystem, Arbeitskopie und Einstellungen.</summary>
/// <remarks>
/// „Nur neuer Code“ (#2374), IDE-Seite: Zugang der Quelle TAtlasNewCodeSource zu Dateisystem und Arbeitskopie
/// (TAtlasVcsDetection, Zeiten der Ablage und der gespeicherten Datei, URIs), die Einstellungen eines Takts
/// (problems.newCode, .base, .days, vcs.provider), das Merken von Schalter und Basis aus dem Fenster und der Stand des
/// Schalters im Fenster „Atlas-Prüfung“ (gedrückt, Basis, gesperrt mit Grund). Hält die eine Quelle des Plugins:
/// Start legt sie mit Anfrage an den Server und dessen Texten aus der Composition an, Release gibt sie frei; Takt
/// (Update), Statuszeile (Status) und Atlas-Statusleiste (AnsweredLines, Notice) lesen sie. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Base.Platform.Problems.NewCodeIde;

interface

uses
  Atlas.Plugin.Problems.NewCode,
  Atlas.IDE.Base.Platform.Problems.NewCodeSource,
  Atlas.IDE.Base.Platform.Problems.Frame;

type
  TAtlasIdeNewCode = class
  strict private
    class var FSource: TAtlasNewCodeSource;
    class var FShown: string;
    /// <summary>Zugang mit ARequest (Server) und ASynced (Texte, die er kennt); beide dürfen fehlen.</summary>
    class function Environment(const ARequest: TAtlasNewCodeRequestFunc;
      const ASynced: TAtlasNewCodeSyncedFunc): TAtlasNewCodeEnvironment; static;
    /// <summary>Einstellungen des Takts; AWindowOn: das Fenster ist eingeschaltet (problems.window). Ist der Schalter
    /// ausgeblendet, gilt „Nur neu“ nicht.</summary>
    class function CurrentSettings(AWindowOn: Boolean): TAtlasNewCodeSettings; static;
  public
    /// <summary>Quelle anlegen (ersetzt eine frühere); ARequest und ASynced dürfen fehlen.</summary>
    class procedure Start(const ARequest: TAtlasNewCodeRequestFunc; const ASynced: TAtlasNewCodeSyncedFunc); static;
    /// <summary>Quelle freigeben; späte Antworten verfallen.</summary>
    class procedure Release; static;
    /// <summary>Takt: AWindowOn (problems.window), Datei im oberen Editor AFileName, Datei des aktiven Projekts
    /// AProject. Ohne Quelle nichts.</summary>
    class procedure Update(AWindowOn: Boolean; const AFileName, AProject: string); static;
    /// <summary>Statuszeile „n neu · m gesamt · Basis“ bzw. Grund der Sperre; '' mit Schalter aus oder ohne Quelle.
    /// </summary>
    class function Status(ANew, AAll: Integer): string; static;
    /// <summary>Geänderte Zeilen; nil mit Schalter aus, gesperrt oder ohne Quelle.</summary>
    class function Lines: IAtlasNewCodeLines; static;
    /// <summary>Lines mit eingerechneter Antwort des Servers; nil ohne (dann sagt Notice, warum).</summary>
    class function AnsweredLines: IAtlasNewCodeLines; static;
    /// <summary>„wird ermittelt“ bzw. der Fehler der letzten Anfrage; '' mit gültiger Antwort oder mit Schalter aus.
    /// </summary>
    class function Notice: string; static;
    /// <summary>Neuer Frame: Stand des Schalters beim nächsten ShowIn ganz neu setzen.</summary>
    class procedure ResetFrame; static;
    /// <summary>Schalter und Basis merken (problems.newCode, problems.newCode.base); unverändert nichts.</summary>
    class procedure Save(AOn: Boolean; const ABase: string); static;
    /// <summary>Filter und Stand des Schalters in AFrame; Liste, Menü und Hinweis nur bei einer Änderung neu.
    /// Ohne Quelle nichts.</summary>
    class procedure ShowIn(AFrame: TAtlasProblemsFrame); static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Problems.Findings,
  Atlas.Plugin.Problems.HiddenControls,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Detection,
  Atlas.Plugin.Lsp.Session.Json,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Platform.Problems.Controller,
  Atlas.IDE.Base.Platform.Problems.NewCodeStatus;

const
  cBaseBranch = 'branch';

{ TAtlasIdeNewCode }

class function TAtlasIdeNewCode.Environment(const ARequest: TAtlasNewCodeRequestFunc;
  const ASynced: TAtlasNewCodeSyncedFunc): TAtlasNewCodeEnvironment;
begin
  Result.Request := ARequest;
  Result.Synced := ASynced;
  Result.Shown :=
    function(AFileName: string): string
    begin
      Result := '';
      if TAtlasProblemsController.Current <> nil then
      begin
        Result := TAtlasProblemsController.Current.TextOf(AFileName);
      end;
    end;
  Result.Detect :=
    function(const AFolder: string; AProvider: TAtlasVcsProvider): TAtlasVcsWorkingCopy
    begin
      Result := TAtlasVcsDetection.Find(AFolder, AProvider);
    end;
  Result.GitDir :=
    function(ARoot: string): string
    begin
      Result := TAtlasVcsDetection.GitDir(ARoot);
    end;
  Result.Age :=
    function(APath: string): Int64
    var
      mTime: TDateTime;
    begin
      Result := -1;
      if FileAge(APath, mTime) then
      begin
        Result := Round(mTime * MSecsPerDay);
      end;
    end;
  Result.PathToUri :=
    function(APath: string): string
    begin
      Result := TLspSessionJson.PathToUri(APath);
    end;
  Result.UriToPath :=
    function(AUri: string): string
    begin
      Result := TLspSessionJson.UriToPath(AUri);
    end;
end;

class function TAtlasIdeNewCode.CurrentSettings(AWindowOn: Boolean): TAtlasNewCodeSettings;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  Result.Enabled := AWindowOn and TAtlasProblemsHiddenControls.NewCodeOn(mSettings.ProblemsNewCode,
    mSettings.ProblemsWindowHiddenControls);
  Result.Base := mSettings.ProblemsNewCodeBase;
  Result.Days := mSettings.ProblemsNewCodeDays;
  Result.Provider := mSettings.VcsProvider;
end;

class procedure TAtlasIdeNewCode.Save(AOn: Boolean; const ABase: string);
var
  mNext: TAtlasPluginSettings;
begin
  mNext := TAtlasSettings.Stored;
  if (mNext.ProblemsNewCode = AOn) and SameText(mNext.ProblemsNewCodeBase, ABase) then
  begin
    Exit;
  end;
  mNext.ProblemsNewCode := AOn;
  mNext.ProblemsNewCodeBase := ABase;
  TAtlasSettings.Update(mNext);
end;

class procedure TAtlasIdeNewCode.Start(const ARequest: TAtlasNewCodeRequestFunc;
  const ASynced: TAtlasNewCodeSyncedFunc);
begin
  Release;
  FSource := TAtlasNewCodeSource.Create(Environment(ARequest, ASynced));
end;

class procedure TAtlasIdeNewCode.Release;
begin
  FreeAndNil(FSource);
  FShown := '';
end;

class procedure TAtlasIdeNewCode.Update(AWindowOn: Boolean; const AFileName, AProject: string);
begin
  if FSource <> nil then
  begin
    FSource.Update(CurrentSettings(AWindowOn), AFileName, AProject, TThread.GetTickCount64);
  end;
end;

class function TAtlasIdeNewCode.Status(ANew, AAll: Integer): string;
begin
  Result := '';
  if FSource <> nil then
  begin
    Result := FSource.Status(ANew, AAll);
  end;
end;

class function TAtlasIdeNewCode.Lines: IAtlasNewCodeLines;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := FSource.Lines;
  end;
end;

class function TAtlasIdeNewCode.AnsweredLines: IAtlasNewCodeLines;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := FSource.AnsweredLines;
  end;
end;

class function TAtlasIdeNewCode.Notice: string;
begin
  Result := '';
  if FSource <> nil then
  begin
    Result := FSource.Notice;
  end;
end;

class procedure TAtlasIdeNewCode.ResetFrame;
begin
  FShown := '';
end;

class procedure TAtlasIdeNewCode.ShowIn(AFrame: TAtlasProblemsFrame);
var
  mFilter: TAtlasFindingFilter;
  mSettings: TAtlasPluginSettings;
  mReason, mBranchReason, mKey: string;
begin
  if FSource = nil then
  begin
    Exit;
  end;
  mFilter := AFrame.View.Filter;
  if mFilter.NewCode <> FSource.Lines then
  begin
    mFilter.NewCode := FSource.Lines;
    AFrame.View.Filter := mFilter;
    AFrame.Refill;
  end;
  mSettings := TAtlasSettings.Current;
  mReason := '';
  if FSource.Block = TAtlasNewCodeBlock.NoVcs then
  begin
    mReason := TAtlasNewCodeStatus.Reason(FSource.Block);
  end;
  mBranchReason := TAtlasNewCodeStatus.Reason(TAtlasNewCodeStatus.Block(FSource.Vcs, cBaseBranch));
  mKey := string.Join('|', [BoolToStr(mSettings.ProblemsNewCode, True), mSettings.ProblemsNewCodeBase,
    IntToStr(mSettings.ProblemsNewCodeDays), mReason, mBranchReason]);
  if mKey = FShown then
  begin
    Exit;
  end;
  FShown := mKey;
  AFrame.NewCodeBar.ShowState(mSettings.ProblemsNewCode, mSettings.ProblemsNewCodeBase,
    mSettings.ProblemsNewCodeDays, mReason, mBranchReason);
end;

initialization

finalization
  TAtlasIdeNewCode.Release;

end.
