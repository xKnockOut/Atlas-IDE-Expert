/// <summary>XMLDoc-Tags in ///-Kommentaren (#435) als Datenquelle der Vervollständigung, lokal ohne Server.</summary>
/// <remarks>Die Vorschläge bildet Atlas.IDE.Editor.Completion.Internals.XmlDocTags.</remarks>
unit Atlas.IDE.Editor.Completion.Providers.XmlDoc;

interface

uses
  Atlas.Plugin.Completion.Contract,
  Atlas.IDE.Editor.Completion.Internals.Async;

type
  TAtlasXmlDocCompletionProvider = class(TAtlasAsyncCompletionProvider)
  public
    /// <summary>Name der Quelle für die Sicherung (#493) und ihre Meldungen, in der Sprache der Oberfläche.
    /// </summary>
    class function ProviderTitle: string; static;
    /// <summary>Quelle mit dem Namen ProviderTitle.</summary>
    constructor Create;
  protected
    function Fetch(const AContext: TAtlasContext; AData: TObject; const ACancelled: TAtlasCancelledFunc;
      const AEmit: TAtlasEmitProc; out AState: TAtlasFetchState): TAtlasCompletionItems; override;
  end;

implementation

uses
  Atlas.IDE.Editor.Completion.Internals.XmlDocTags,
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit (#1458).</summary>
  TXmlDocText = (CompletionXMLDoc);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TXmlDocText] of TAtlasUiText = (
    (De: 'Vervollständigung (XMLDoc)'; En: 'Completion (XMLDoc)'));

{ TAtlasXmlDocCompletionProvider }

constructor TAtlasXmlDocCompletionProvider.Create;
begin
  inherited Create;
  Name := ProviderTitle;
end;

function TAtlasXmlDocCompletionProvider.Fetch(const AContext: TAtlasContext; AData: TObject;
  const ACancelled: TAtlasCancelledFunc; const AEmit: TAtlasEmitProc;
  out AState: TAtlasFetchState): TAtlasCompletionItems;
begin
  AState := Default(TAtlasFetchState);
  Result := TAtlasXmlDocTags.Suggest(AContext.Text, AContext.Line, AContext.Character);
end;

class function TAtlasXmlDocCompletionProvider.ProviderTitle: string;
begin
  Result := cTexts[TXmlDocText.CompletionXMLDoc].Text;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Editor.Completion.Providers.XmlDoc', cTexts);

end.
