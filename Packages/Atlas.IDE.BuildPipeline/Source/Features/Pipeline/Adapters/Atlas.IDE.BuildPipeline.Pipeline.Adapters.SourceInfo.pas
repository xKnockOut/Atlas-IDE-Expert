/// <summary>Teilnehmer an den Compile-Ereignissen, der vor dem Bauen die Include-Datei mit dem Quelltextstand schreibt
/// (#2628, #532).</summary>
/// <remarks>Datei, Versionsschlüssel und Build-Nummer; Text und Entscheidungen liegen in
/// Atlas.IDE.BuildPipeline.Pipeline.Internals.SourceInfo. Einstellungen, Stand, Platte und Projektoptionen
/// reicht die Shell herein. Nach dem Build steht der Versionsschlüssel wieder wie vorher; bricht ein anderer Teilnehmer
/// den Build ab, auch die Build-Nummer (#4569). Bricht nie ab. Nur im Hauptthread.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Adapters.SourceInfo;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.SourceInfo;

type
  /// <summary>Teilnehmer an den Compile-Ereignissen (#527): schreibt die Include-Datei vor dem Bauen; bricht nie
  /// ab.</summary>
  TAtlasSourceInfoParticipant = class(TAtlasCompileParticipant)
  private
    FSettings: TAtlasSourceInfoSettingsFunc;
    FValues: TAtlasSourceInfoValuesFunc;
    FIo: TAtlasSourceInfoIo;
    /// <summary>Alter Wert von VerInfo_Keys je Projekt, solange der Versionsschlüssel gesetzt ist.</summary>
    FSavedKeys: TDictionary<string, string>;
    /// <summary>Build-Nummer je Projekt vor dem Erhöhen, bis der Build endet.</summary>
    FSavedBuilds: TDictionary<string, string>;
    /// <summary>Schreibt die Include-Datei mit AValues, aber nur, wenn sich ihr Inhalt ändern muss.</summary>
    procedure WriteFile(const AProject: TAtlasCompileProject; const ASettings: TAtlasSourceInfoSettings;
      const AValues: TAtlasSourceInfoValues);
    /// <summary>Trägt den Stand unter dem Versionsschlüssel in VerInfo_Keys ein und merkt den alten Wert; ohne
    /// Schlüssel oder Wert nichts.</summary>
    procedure SetKey(const AProject: TAtlasCompileProject; const ASettings: TAtlasSourceInfoSettings;
      const AValues: TAtlasSourceInfoValues);
    /// <summary>Erhöht die Build-Nummer in den Projektoptionen von AProject um eins.</summary>
    procedure RaiseBuild(const AProject: TAtlasCompileProject);
    /// <summary>Schreibt den in ASaved gemerkten Wert der Option AOption von AProject zurück und vergisst ihn; ohne
    /// gemerkten Wert nichts.</summary>
    procedure Restore(ASaved: TDictionary<string, string>; const AProject: TAtlasCompileProject;
      const AOption: string);
  public
    /// <summary>ASettings und AValues liefern Einstellungen und Werte je Build, AIo liest und schreibt Datei und
    /// Projektoptionen.</summary>
    constructor Create(const ASettings: TAtlasSourceInfoSettingsFunc; const AValues: TAtlasSourceInfoValuesFunc;
      const AIo: TAtlasSourceInfoIo);
    destructor Destroy; override;
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean; override;
    procedure CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string); override;
    procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
      ADurationMs: Int64); override;
  end;

implementation

uses
  Atlas.IDE.BuildPipeline.Pipeline.Internals.SourceInfo;

{ TAtlasSourceInfoParticipant }

constructor TAtlasSourceInfoParticipant.Create(const ASettings: TAtlasSourceInfoSettingsFunc;
  const AValues: TAtlasSourceInfoValuesFunc; const AIo: TAtlasSourceInfoIo);
begin
  inherited Create;
  FSettings := ASettings;
  FValues := AValues;
  FIo := AIo;
  FSavedKeys := TDictionary<string, string>.Create;
  FSavedBuilds := TDictionary<string, string>.Create;
end;

destructor TAtlasSourceInfoParticipant.Destroy;
begin
  FSavedBuilds.Free;
  FSavedKeys.Free;
  inherited Destroy;
end;

procedure TAtlasSourceInfoParticipant.WriteFile(const AProject: TAtlasCompileProject;
  const ASettings: TAtlasSourceInfoSettings; const AValues: TAtlasSourceInfoValues);
var
  mFileName: string;
  mText: string;
begin
  mFileName := TAtlasSourceInfo.FileNameFor(AProject.FileName, ASettings.FileName);
  mText := TAtlasSourceInfo.Text(AValues);
  if TAtlasSourceInfo.NeedsWrite(FIo.ReadFile(mFileName), mText, AProject.Kind) then
  begin
    FIo.WriteFile(mFileName, mText);
  end;
end;

procedure TAtlasSourceInfoParticipant.SetKey(const AProject: TAtlasCompileProject;
  const ASettings: TAtlasSourceInfoSettings; const AValues: TAtlasSourceInfoValues);
var
  mOld: string;
  mValue: string;
begin
  mValue := TAtlasSourceInfo.KeyValue(AValues);
  if (ASettings.VersionKey = '') or (mValue = '') then
  begin
    Exit;
  end;
  // Ist noch ein Wert gemerkt, blieb ein Build ohne Ende: In den Optionen steht dann der geänderte, nicht der alte.
  if not FSavedKeys.TryGetValue(AProject.FileName, mOld) then
  begin
    mOld := FIo.ReadOption(AProject.FileName, TAtlasSourceInfo.cKeysOption);
    FSavedKeys.Add(AProject.FileName, mOld);
  end;
  FIo.WriteOption(AProject.FileName, TAtlasSourceInfo.cKeysOption,
    TAtlasSourceInfo.WithKey(mOld, ASettings.VersionKey, mValue));
end;

procedure TAtlasSourceInfoParticipant.RaiseBuild(const AProject: TAtlasCompileProject);
var
  mOld: string;
begin
  mOld := FIo.ReadOption(AProject.FileName, TAtlasSourceInfo.cBuildOption);
  // Immer der Wert vor diesem Build: Die Nummer eines Builds ohne Ende bleibt vergeben.
  FSavedBuilds.AddOrSetValue(AProject.FileName, mOld);
  FIo.WriteOption(AProject.FileName, TAtlasSourceInfo.cBuildOption, IntToStr(StrToIntDef(Trim(mOld), 0) + 1));
end;

procedure TAtlasSourceInfoParticipant.Restore(ASaved: TDictionary<string, string>;
  const AProject: TAtlasCompileProject; const AOption: string);
var
  mOld: string;
begin
  if ASaved.TryGetValue(AProject.FileName, mOld) then
  begin
    ASaved.Remove(AProject.FileName);
    FIo.WriteOption(AProject.FileName, AOption, mOld);
  end;
end;

function TAtlasSourceInfoParticipant.CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
var
  mSettings: TAtlasSourceInfoSettings;
  mValues: TAtlasSourceInfoValues;
begin
  AReason := '';
  Result := False;
  mSettings := FSettings(AProject);
  if not TAtlasSourceInfo.Applies(mSettings, AProject) then
  begin
    Exit;
  end;
  if mSettings.Increment then
  begin
    RaiseBuild(AProject);
  end;
  if not FValues(AProject, mValues) then
  begin
    Exit;
  end;
  WriteFile(AProject, mSettings, mValues);
  SetKey(AProject, mSettings, mValues);
end;

procedure TAtlasSourceInfoParticipant.CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string);
begin
  Restore(FSavedKeys, AProject, TAtlasSourceInfo.cKeysOption);
  Restore(FSavedBuilds, AProject, TAtlasSourceInfo.cBuildOption);
end;

procedure TAtlasSourceInfoParticipant.ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
  ADurationMs: Int64);
begin
  Restore(FSavedKeys, AProject, TAtlasSourceInfo.cKeysOption);
  // Der Build lief: Seine Nummer ist vergeben.
  FSavedBuilds.Remove(AProject.FileName);
end;

end.
