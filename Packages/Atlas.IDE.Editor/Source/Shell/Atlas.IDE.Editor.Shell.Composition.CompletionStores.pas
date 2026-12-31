/// <summary>Verlauf und Favoriten der Vervollständigung für die Dauer des Moduls.</summary>
/// <remarks>
/// Die Vervollständigung, die Optionsseite und der Befehl „Verlauf zurücksetzen“ arbeiten mit demselben Verlauf (#418)
/// und denselben Favoriten (#458). Diese Unit legt beide beim ersten Zugriff an und gibt sie beim Abmelden nach dem
/// Speichern ab; die Features bekommen sie als Interface. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Shell.Composition.CompletionStores;

interface

uses
  Atlas.Plugin.Completion.History,
  Atlas.Plugin.Completion.SavedFavorites;

/// <summary>Verlauf der lernenden Gewichtung.</summary>
function EditorCompletionHistory: IAtlasIdeHistory;
/// <summary>Angeheftete Favoriten.</summary>
function EditorCompletionFavorites: IAtlasIdeFavorites;
/// <summary>„Verlauf zurücksetzen“ der Befehlspalette.</summary>
procedure ResetCompletionHistory;
/// <summary>Beim Abmelden: speichern und loslassen.</summary>
procedure ReleaseCompletionStores;

implementation

var
  GHistory: IAtlasIdeHistory;
  GFavorites: IAtlasIdeFavorites;

function EditorCompletionHistory: IAtlasIdeHistory;
begin
  if GHistory = nil then
  begin
    GHistory := TAtlasIdeHistory.Create(TAtlasIdeHistory.FileName);
  end;
  Result := GHistory;
end;

function EditorCompletionFavorites: IAtlasIdeFavorites;
begin
  if GFavorites = nil then
  begin
    GFavorites := TAtlasIdeFavorites.Create(TAtlasIdeFavorites.FileName);
  end;
  Result := GFavorites;
end;

procedure ResetCompletionHistory;
begin
  EditorCompletionHistory.Reset;
end;

procedure ReleaseCompletionStores;
begin
  if GHistory <> nil then
  begin
    GHistory.Save;
    GHistory := nil;
  end;
  if GFavorites <> nil then
  begin
    GFavorites.Save;
    GFavorites := nil;
  end;
end;

end.
