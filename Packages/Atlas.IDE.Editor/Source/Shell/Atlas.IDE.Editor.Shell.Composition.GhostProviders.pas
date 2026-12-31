/// <summary>Zugang der Tipphilfen zu den Anbietern des Schattentexts.</summary>
/// <remarks>Teil der Kompositionswurzel: reicht die Liste von Base (TAtlasGhostProviders) als Methodenreferenzen
/// weiter. Composition.Editing gibt sie an das Feature der Tipphilfen.</remarks>
unit Atlas.IDE.Editor.Shell.Composition.GhostProviders;

interface

uses
  Atlas.IDE.Editor.Typing.Contract.GhostProviders;

/// <summary>Zugang zu den Anbietern des Schattentexts aus der Liste von Base; die Hosting-Units leeren ihn beim
/// Abmelden.</summary>
function GhostProviders: TAtlasGhostProviderAccess;

implementation

uses
  Atlas.IDE.Base.Foundation.GhostSuggestions,
  Atlas.IDE.Base.Core.GhostSuggestions;

function GhostProviders: TAtlasGhostProviderAccess;
begin
  Result.Add :=
    procedure(const AProvider: IAtlasGhostProvider)
    begin
      TAtlasGhostProviders.Add(AProvider);
    end;
  Result.Remove :=
    procedure(const AProvider: IAtlasGhostProvider)
    begin
      TAtlasGhostProviders.Remove(AProvider);
    end;
  Result.Find :=
    function(AProvider: Pointer): IAtlasGhostProvider
    begin
      Result := TAtlasGhostProviders.Find(AProvider);
    end;
  Result.Watch :=
    procedure(const ARemoving: TAtlasGhostRemoving)
    begin
      TAtlasGhostProviders.Watch(ARemoving);
    end;
  Result.List :=
    function: TArray<IAtlasGhostProvider>
    begin
      Result := TAtlasGhostProviders.List;
    end;
  Result.AnyEnabled :=
    function: Boolean
    begin
      Result := TAtlasGhostProviders.AnyEnabled;
    end;
end;

end.
