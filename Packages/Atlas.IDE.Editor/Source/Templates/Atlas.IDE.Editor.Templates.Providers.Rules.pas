/// <summary>Stellt die Rechnungen der Code-Vorlagen als IAtlasTemplateRules für den Editorteil bereit.</summary>
/// <remarks>
/// Stellt die Rechnungen der Code-Vorlagen (#2656) als IAtlasTemplateRules für den Editorteil bereit: Ausdrücke
/// (Atlas.IDE.Editor.Templates.Expressions), Abfrage beim Server (.Answer) und mitgelieferte Vorlagen (.Builtins).
/// Die Composition reicht sie beim Anmelden an Atlas.IDE.Editor.Templates.Hosting.Scripts.</remarks>
unit Atlas.IDE.Editor.Templates.Providers.Rules;

interface

uses
  System.JSON,
  Atlas.IDE.Editor.Templates.Contract;

type
  TAtlasTemplateRules = class(TInterfacedObject, IAtlasTemplateRules)
  public
    /// <inheritdoc/>
    function Run(const AScript: string; const AValues: TAtlasTemplateValues): TAtlasTemplateRun;
    /// <inheritdoc/>
    function NeedsServer(const AScript: string): Boolean;
    /// <inheritdoc/>
    function Arguments(const AUri: string; ALine, ACharacter: Integer): string;
    /// <inheritdoc/>
    function ReadAnswer(const AAnswer: TJSONValue; var AValues: TAtlasTemplateValues): Boolean;
    /// <inheritdoc/>
    function IssueKey(const AKey: string): string;
    /// <inheritdoc/>
    function Builtins(const ALanguage: string): TArray<TAtlasTemplateFile>;
    /// <inheritdoc/>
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
