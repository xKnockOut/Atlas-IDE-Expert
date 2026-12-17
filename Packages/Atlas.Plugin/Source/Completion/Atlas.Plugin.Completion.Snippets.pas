/// <summary>Daten der Code-Vorlagen als Alias der Typen aus dem Vertrag der Vervollständigung.</summary>
/// <remarks>
/// Daten der Code-Vorlagen (#51): Vorlage, Liste und eingesetzter Text mit Platzhaltern. Die Records gehen über
/// Package-Grenzen (#2935) und stehen deshalb im Contract (Atlas.Plugin.Completion.Contract); hier als Alias. Lesen,
/// Schreiben und Einsetzen bleiben in Atlas.Plugin.Completion.SnippetFormat.
/// </remarks>
unit Atlas.Plugin.Completion.Snippets;

interface

uses
  Atlas.Plugin.Completion.Contract;

type
  TAtlasSnippetOrigin = Atlas.Plugin.Completion.Contract.TAtlasSnippetOrigin;
  TAtlasSnippet = Atlas.Plugin.Completion.Contract.TAtlasSnippet;
  TAtlasSnippetList = Atlas.Plugin.Completion.Contract.TAtlasSnippetList;
  TAtlasSnippetStop = Atlas.Plugin.Completion.Contract.TAtlasSnippetStop;
  TAtlasSnippetExpansion = Atlas.Plugin.Completion.Contract.TAtlasSnippetExpansion;

implementation

end.
