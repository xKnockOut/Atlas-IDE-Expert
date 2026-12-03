unit Atlas.IDE.Editor.Templates.Providers.Rules;

// Stellt die Rechnungen der Code-Vorlagen (#2656) als IAtlasTemplateRules für den Editorteil bereit: Ausdrücke
// (Atlas.IDE.Editor.Templates.Expressions), Abfrage beim Server (.Answer) und mitgelieferte Vorlagen (.Builtins).
// Die Composition reicht sie beim Anmelden an Atlas.IDE.Editor.Templates.Hosting.Scripts.

interface

uses
  System.JSON,
  Atlas.IDE.Editor.Templates.Contract;

type
  TAtlasTemplateRules = class(TInterfacedObject, IAtlasTemplateRules)
  public
    function Run(const AScript: string; const AValues: TAtlasTemplateValues): TAtlasTemplateRun;
    function NeedsServer(const AScript: string): Boolean;
    function Arguments(const AUri: string; ALine, ACharacter: Integer): string;
    function ReadAnswer(const AAnswer: TJSONValue; var AValues: TAtlasTemplateValues): Boolean;
    function IssueKey(const AKey: string): string;
    function Builtins(const ALanguage: string): TArray<TAtlasTemplateFile>;
    function UsesAtlas(const AScriptLanguages: TArray<string>): Boolean;
    /// <summary>Neue Instanz als Vertrag.</summary>
    class function New: IAtlasTemplateRules; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Templates.Expressions,
  Atlas.IDE.Editor.Templates.Answer,
  Atlas.IDE.Editor.Templates.Builtins;

{ TAtlasTemplateRules }

class function TAtlasTemplateRules.New: IAtlasTemplateRules;
begin
  Result := TAtlasTemplateRules.Create;
end;

function TAtlasTemplateRules.Run(const AScript: string; const AValues: TAtlasTemplateValues): TAtlasTemplateRun;
begin
  Result := TAtlasTemplateExpressions.Run(AScript, AValues);
end;

function TAtlasTemplateRules.NeedsServer(const AScript: string): Boolean;
begin
  Result := TAtlasTemplateExpressions.NeedsServer(AScript);
end;

function TAtlasTemplateRules.Arguments(const AUri: string; ALine, ACharacter: Integer): string;
begin
  Result := TAtlasTemplateAnswer.Arguments(AUri, ALine, ACharacter);
end;

function TAtlasTemplateRules.ReadAnswer(const AAnswer: TJSONValue; var AValues: TAtlasTemplateValues): Boolean;
begin
  Result := TAtlasTemplateAnswer.Read(AAnswer, AValues);
end;

function TAtlasTemplateRules.IssueKey(const AKey: string): string;
begin
  Result := TAtlasTemplateAnswer.IssueKey(AKey);
end;

function TAtlasTemplateRules.Builtins(const ALanguage: string): TArray<TAtlasTemplateFile>;
begin
  Result := TAtlasTemplateBuiltins.All(ALanguage);
end;

function TAtlasTemplateRules.UsesAtlas(const AScriptLanguages: TArray<string>): Boolean;
begin
  Result := TAtlasTemplateBuiltins.UsesAtlas(AScriptLanguages);
end;

end.
