/// <summary>Oberflächentexte für das Neuladen von Design-Packages (#534) auf Deutsch und Englisch.</summary>
/// <remarks>Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Build.PackageReload.Hosting.Texts;

interface

uses
  Atlas.IDE.Build.PackageReload.Contract;

{$SCOPEDENUMS ON}

type
  TAtlasPackageReloadTextId = (
    AskTitle, AskText, AskClose, AskKeep, Reloaded, ReloadedOld, ReloadFailed, UnloadFailed, SkippedForms,
    FormNotClosed, AtlasNote);

  TAtlasPackageReloadStrings = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasPackageReloadTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasPackageReloadTextId; const AArgs: array of const): string; static;
    /// <summary>Text der Meldung ANote des Ablaufs, mit Platzhaltern wie Format.</summary>
    class function NoteText(ANote: TAtlasPackageReloadNote): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasPackageReloadTextId] of string = (
    ('Package austauschen',
     'Offene Formulare nutzen Komponenten aus %s: %s. Zum Austauschen müssen sie geschlossen werden.',
     'Formulare schließen und austauschen',
     'Ohne Austausch bauen',
     'Package %s neu geladen.',
     'Der Build ist fehlgeschlagen: Package %s ist wieder in der alten Fassung geladen.',
     'Package %s lässt sich nicht neu laden; die IDE lädt es beim nächsten Start.',
     'Package %s lässt sich nicht entladen; der Build läuft ohne Austausch.',
     'Package %s wird nicht ausgetauscht: Formulare nutzen seine Komponenten (%s).',
     'Package %s wird nicht ausgetauscht: Das Formular %s bleibt offen.',
     'Neu gebautes Atlas wird nach dem IDE-Neustart aktiv.'),
    ('Replace package',
     'Open forms use components from %s: %s. They have to be closed to replace the package.',
     'Close forms and replace',
     'Build without replacing',
     'Package %s reloaded.',
     'The build failed: package %s is loaded again in its old version.',
     'Package %s cannot be reloaded; the IDE loads it at the next start.',
     'Package %s cannot be unloaded; the build runs without replacing it.',
     'Package %s is not replaced: forms use its components (%s).',
     'Package %s is not replaced: the form %s stays open.',
     'The rebuilt Atlas becomes active after the IDE restarts.'));

const
  cNoteTexts: array[TAtlasPackageReloadNote] of TAtlasPackageReloadTextId = (TAtlasPackageReloadTextId.Reloaded,
    TAtlasPackageReloadTextId.ReloadedOld, TAtlasPackageReloadTextId.ReloadFailed,
    TAtlasPackageReloadTextId.UnloadFailed, TAtlasPackageReloadTextId.SkippedForms,
    TAtlasPackageReloadTextId.FormNotClosed, TAtlasPackageReloadTextId.AtlasNote);

class function TAtlasPackageReloadStrings.Text(AId: TAtlasPackageReloadTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasPackageReloadStrings.Fmt(AId: TAtlasPackageReloadTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

class function TAtlasPackageReloadStrings.NoteText(ANote: TAtlasPackageReloadNote): string;
begin
  Result := Text(cNoteTexts[ANote]);
end;

end.
