/// <summary>Wirksame Compiler-Schalter an der Cursorposition (atlas/compilerSwitches, #558): Präprozessor mit den
/// Symbolen und Optionen des Projekts, Ergebnis je Schalter mit Herkunft.</summary>
/// <remarks>
/// Wirksame Compiler-Schalter an der Cursorposition (#558), Anfrage
/// atlas/compilerSwitches mit textDocument und position. Der Präprozessor (#15)
/// läuft mit den Symbolen und Schalterständen des Projekts und den
/// Include-Dateien über die ganze Datei; TCompilerSwitches spielt die
/// Direktiven bis zur Position nach. Antwort:
///   { configuration, platform, hasProject, summary,
///     switches: [{ name, longName, value, projectValue, deviates, origin }],
///     hints, warnings: { … wie oben },
///     warns: [{ name, value, projectValue, deviates, origin }],
///     defines: [{ name, origin }] }
/// origin: { kind: "default" | "project" | "directive" | "include", text,
/// file, line } (file und line nur bei Direktiven).</remarks>
unit Lsp.Internals.CompilerSwitchAnswer;

interface

uses
  Atlas.Common.Pascal.Contract,
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Pascal.CompilerSwitches;

type
  /// <summary>Was zum Projekt einer Datei bekannt ist; aus Lsp.Internals.DirectiveContexts.</summary>
  TCompilerSwitchContext = record
    FileName: string;
    ResolveInclude: TIncludeResolver;
    HasProject: Boolean;
    Configuration: string;
    Platform: string;
    Input: TCompilerSwitchInput;
    /// <summary>Antwort auf Declared(X) in Direktiven; nil = unbekannt.</summary>
    Declared: TDeclaredFunc;
  end;

  /// <summary>Stand der Compilerschalter an einer Stelle und seine Antwort als JSON.</summary>
  TCompilerSwitchAnswer = class
  public
    /// <summary>Stand an APosition von AText.</summary>
    class function StateAt(const AText: string; const APosition: TTextPosition;
      const AContext: TCompilerSwitchContext): TCompilerSwitchState; static;
    /// <summary>Antwort wie im Kopf beschrieben; gehört dem Aufrufer.</summary>
    class function ToJson(const AState: TCompilerSwitchState; const AContext: TCompilerSwitchContext): TJSONObject;
      static;
    /// <summary>Ein Schalter wie in switches (für #840); gehört dem Aufrufer.</summary>
    class function EntryToJson(const AEntry: TSwitchEntry): TJSONObject; static;
  end;

implementation

uses
  System.Generics.Collections;

const
  cOriginKinds: array[TSwitchOriginKind] of string = ('default', 'project', 'directive', 'include');

function OriginJson(const AOrigin: TSwitchOrigin): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('kind', cOriginKinds[AOrigin.Kind]);
  Result.AddPair('text', AOrigin.Text);
  if AOrigin.FileName <> '' then
  begin
    Result.AddPair('file', AOrigin.FileName);
    Result.AddPair('line', TJSONNumber.Create(AOrigin.Line));
  end;
end;

function EntryJson(const AEntry: TSwitchEntry; AWithValue: Boolean): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', AEntry.Name);
  if AWithValue then
  begin
    if AEntry.LongName <> '' then
    begin
      Result.AddPair('longName', AEntry.LongName);
    end;
    Result.AddPair('value', AEntry.Value);
    Result.AddPair('projectValue', AEntry.ProjectValue);
    Result.AddPair('deviates', TJSONBool.Create(AEntry.Deviates));
  end;
  Result.AddPair('origin', OriginJson(AEntry.Origin));
end;

function EntriesJson(const AEntries: TSwitchEntries; AWithValue: Boolean): TJSONArray;
var
  mEntry: TSwitchEntry;
begin
  Result := TJSONArray.Create;
  for mEntry in AEntries do
  begin
    Result.AddElement(EntryJson(mEntry, AWithValue));
  end;
end;

{ TCompilerSwitchAnswer }

class function TCompilerSwitchAnswer.StateAt(const AText: string; const APosition: TTextPosition;
  const AContext: TCompilerSwitchContext): TCompilerSwitchState;
var
  mOptions: TPreprocessorOptions;
begin
  mOptions := TPreprocessorOptions.Default;
  mOptions.Defines := AContext.Input.Defines;
  mOptions.FileName := AContext.FileName;
  mOptions.ResolveInclude := AContext.ResolveInclude;
  mOptions.Declared := AContext.Declared;
  Result := TCompilerSwitches.At(TPascalPreprocessor.Process(AText, mOptions), APosition, AContext.Input);
end;

class function TCompilerSwitchAnswer.ToJson(const AState: TCompilerSwitchState;
  const AContext: TCompilerSwitchContext): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('configuration', AContext.Configuration);
  Result.AddPair('platform', AContext.Platform);
  Result.AddPair('hasProject', TJSONBool.Create(AContext.HasProject));
  Result.AddPair('summary', AState.Summary);
  Result.AddPair('switches', EntriesJson(AState.Switches, True));
  Result.AddPair('hints', EntryJson(AState.Hints, True));
  Result.AddPair('warnings', EntryJson(AState.Warnings, True));
  Result.AddPair('warns', EntriesJson(AState.Warns, True));
  Result.AddPair('defines', EntriesJson(AState.Defines, False));
end;

class function TCompilerSwitchAnswer.EntryToJson(const AEntry: TSwitchEntry): TJSONObject;
begin
  Result := EntryJson(AEntry, True);
end;

end.
