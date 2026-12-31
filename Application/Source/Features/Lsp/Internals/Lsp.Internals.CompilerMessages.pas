/// <summary>Gemeinsames der Befehle zu Compilermeldungen: Dienste des Hosts und Sprache der Antwort.</summary>
unit Lsp.Internals.CompilerMessages;

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Compiler.Explain,
  Atlas.Common.Compiler.TrapCatalog;

type
  /// <summary>Fallenkatalog des Projekts zu einer Datei (compiler.trapCatalog); leer ohne.</summary>
  TLspTrapCatalogFunc = reference to function(const AFileName: string): TProjectTrapCatalog;
  /// <summary>Delphi-Version (BDS) zu einer Datei; '' = unbekannt.</summary>
  TLspDelphiVersionFunc = reference to function(const AFileName: string): string;

  /// <summary>Was der Befehl vom Host braucht; jede Methodenreferenz darf nil sein.</summary>
  TLspCompilerExplainServices = record
    ReadText: TDocumentReadText;
    Fixes: TCompilerExplainFixes;
    Rules: TCompilerExplainRules;
    TrapsFor: TLspTrapCatalogFunc;
    DelphiVersionFor: TLspDelphiVersionFunc;
  end;

  TCompilerMessageLanguage = class
  public
    /// <summary>Sprache aus language ("de", "en") der Argumente; sonst die des Servers.</summary>
    class function LanguageOf(const AArguments: TJSONObject): TTextLanguage; static;
  end;

implementation

uses
  System.SysUtils;

{ TCompilerMessageLanguage }

class function TCompilerMessageLanguage.LanguageOf(const AArguments: TJSONObject): TTextLanguage;
var
  mCode: string;
begin
  Result := TAtlasLocale.Language;
  mCode := LowerCase(Trim(AArguments.GetValue<string>('language', '')));
  if mCode = TAtlasLocale.Code(TTextLanguage.German) then
  begin
    Result := TTextLanguage.German;
  end
  else if mCode = TAtlasLocale.Code(TTextLanguage.English) then
  begin
    Result := TTextLanguage.English;
  end;
end;

end.
