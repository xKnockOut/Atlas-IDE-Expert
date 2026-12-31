/// <summary>Wertet Skripte der Code-Vorlagen für die Engine „atlas“ von Base aus.</summary>
/// <remarks>
/// Stellt IAtlasCodeTemplateScripts bereit (#2656): Datum, begonnenes Issue (über die Shell aus dem Modul Tracker)
/// und, wenn das Skript sie braucht, Ort der Schreibmarke, Präfixe der Namensregel und Benutzer
/// (IAtlasTemplatePlace, Hosting). Ohne Server oder Tracker bleiben diese Werte leer; die Vorlage bricht nicht ab.
/// Unbekannte Ausdrücke landen im Protokoll. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Templates.Adapters.Scripts;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.CodeTemplates,
  Atlas.IDE.Editor.Templates.Contract;

type
  /// <summary>Skripte der Engine „atlas“.</summary>
  TAtlasTemplateScriptsAdapter = class(TInterfacedObject, IAtlasCodeTemplateScripts)
  private
    FRules: IAtlasTemplateRules;
    FPlace: IAtlasTemplatePlace;
    FIssue: TAtlasTemplateIssueFunc;
    FEnabled: TFunc<Boolean>;
    /// <summary>Werte für AScript: Platzhalter ACurrent, Datum, begonnenes Issue und, wenn nötig, der Ort der
    /// Schreibmarke.</summary>
    function Values(const AScript: string; const ACurrent: TArray<TAtlasCodeTemplatePoint>): TAtlasTemplateValues;
  public
    /// <summary>ARules rechnet, APlace nennt den Ort der Schreibmarke, AIssue das begonnene Issue (nil ohne);
    /// solange AEnabled False liefert, gibt Run nichts zurück.</summary>
    constructor Create(const ARules: IAtlasTemplateRules; const APlace: IAtlasTemplatePlace;
      const AIssue: TAtlasTemplateIssueFunc; const AEnabled: TFunc<Boolean>);
    /// <inheritdoc/>
    function Run(const AScript: string; const ACurrent: TArray<TAtlasCodeTemplatePoint>):
      TArray<TAtlasCodeTemplatePoint>;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasTemplateScriptsAdapter }

constructor TAtlasTemplateScriptsAdapter.Create(const ARules: IAtlasTemplateRules; const APlace: IAtlasTemplatePlace;
  const AIssue: TAtlasTemplateIssueFunc; const AEnabled: TFunc<Boolean>);
begin
  inherited Create;
  FRules := ARules;
  FPlace := APlace;
  FIssue := AIssue;
  FEnabled := AEnabled;
end;

function TAtlasTemplateScriptsAdapter.Values(const AScript: string;
  const ACurrent: TArray<TAtlasCodeTemplatePoint>): TAtlasTemplateValues;
var
  mKey, mTitle: string;
begin
  Result := Default(TAtlasTemplateValues);
  Result.Points := ACurrent;
  Result.Date := FormatDateTime('yyyy"-"mm"-"dd', System.SysUtils.Date);
  if Assigned(FIssue) and FIssue(mKey, mTitle) then
  begin
    Result.Issue := FRules.IssueKey(mKey);
    Result.IssueTitle := mTitle;
  end;
  if FRules.NeedsServer(AScript) then
  begin
    FPlace.Read(Result);
  end;
end;

function TAtlasTemplateScriptsAdapter.Run(const AScript: string;
  const ACurrent: TArray<TAtlasCodeTemplatePoint>): TArray<TAtlasCodeTemplatePoint>;
var
  mRun: TAtlasTemplateRun;
  mUnknown: string;
begin
  Result := nil;
  if not FEnabled() then
  begin
    Exit;
  end;
  mRun := FRules.Run(AScript, Values(AScript, ACurrent));
  for mUnknown in mRun.Unknown do
  begin
    TAtlasGuard.Log('Code-Vorlagen: unbekannter Ausdruck im Skript „atlas“: ' + TAtlasGuard.MessageText(mUnknown));
  end;
  Result := mRun.Points;
end;

end.
