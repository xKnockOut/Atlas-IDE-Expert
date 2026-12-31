/// <summary>Zugang des Editorteils zu den Anbietern der Schattentext-Vorschläge.</summary>
/// <remarks>
/// Zugang des Editorteils zu den Anbietern der Schattentext-Vorschläge (#1890) aus
/// Atlas.IDE.Base.Foundation.GhostSuggestions. Die Composition füllt ihn aus der Anbieterliste von Base;
/// Atlas.IDE.Editor.Typing.Hosting.Ghost und .Hosting.LearnedSuggestions leeren ihn beim Abmelden.</remarks>
unit Atlas.IDE.Editor.Typing.Hosting.GhostProviders;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.GhostSuggestions;

type
  TAtlasGhostProviderEvent = reference to procedure(const AProvider: IAtlasGhostProvider);
  TAtlasGhostProviderFind = reference to function(AProvider: Pointer): IAtlasGhostProvider;
  TAtlasGhostProviderWatch = reference to procedure(const ARemoving: TAtlasGhostRemoving);
  TAtlasGhostProviderList = reference to function: TArray<IAtlasGhostProvider>;

  /// <summary>Zugang zu den angemeldeten Anbietern; leer (Default) nach dem Abmelden.</summary>
  TAtlasGhostProviderAccess = record
    /// <summary>Meldet einen Anbieter an.</summary>
    Add: TAtlasGhostProviderEvent;
    /// <summary>Meldet ihn ab; kehrt erst zurück, wenn ihn nichts mehr erreicht.</summary>
    Remove: TAtlasGhostProviderEvent;
    /// <summary>Angemeldeter Anbieter zum Zeiger des Interfaces oder nil.</summary>
    Find: TAtlasGhostProviderFind;
    /// <summary>Aufräumen beim Abmelden eines Anbieters; nil löst es.</summary>
    Watch: TAtlasGhostProviderWatch;
    List: TAtlasGhostProviderList;
    /// <summary>Mindestens ein eingeschalteter Anbieter?</summary>
    AnyEnabled: TFunc<Boolean>;
  end;

implementation

end.
