/// <summary>Ansichtstexte des Fensters „Arbeitskopien“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Ansichtstexte des Fensters Arbeitskopien (#1905) auf Deutsch und Englisch. Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.VersionControl.WorkingCopies.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasVcsWorkingCopiesTextId = (
    VcsWorkingCopiesTitle, VcsWorkingCopiesColumnCopy, VcsWorkingCopiesColumnPath, VcsWorkingCopiesColumnRevision,
    VcsWorkingCopiesColumnChanged, VcsWorkingCopiesColumnIncoming, VcsWorkingCopiesFixed, VcsWorkingCopiesLoading,
    VcsWorkingCopiesChecking, VcsWorkingCopiesNotChecked, VcsWorkingCopiesForeign, VcsWorkingCopiesCheckServer,
    VcsWorkingCopiesUpdateAll, VcsWorkingCopiesUpdateOnly, VcsWorkingCopiesClose, VcsWorkingCopiesMenuUpdate,
    VcsWorkingCopiesMenuUpdateOnly, VcsWorkingCopiesMenuPin, VcsWorkingCopiesMenuOpenFolder, VcsWorkingCopiesHint,
    VcsWorkingCopiesPinConfirm, VcsWorkingCopiesPinned, VcsWorkingCopiesPinFailed, VcsWorkingCopiesUpdated,
    VcsWorkingCopiesUpToDate, VcsWorkingCopiesUpdateFailed, VcsWorkingCopiesNoVcs);

  TAtlasVcsWorkingCopiesTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasVcsWorkingCopiesTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasVcsWorkingCopiesTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasVcsWorkingCopiesTextId] of string = (
    ('Arbeitskopien – %s',
     'Arbeitskopie',
     'Pfad im Repository',
     'Revision',
     'Geändert',
     'Neu auf dem Server',
     '%s · fest',
     'wird ermittelt …',
     'prüft …',
     'auf Klick',
     'anderes Repository: %s',
     'Server prüfen',
     'Aktualisieren (mit Externals)',
     'Nur %s aktualisieren',
     'Schließen',
     'Aktualisieren',
     'Nur diese aktualisieren',
     'Revision festschreiben …',
     'Ordner öffnen',
     'Doppelklick öffnet den Ordner. „Neu auf dem Server“ fragt den Server erst auf Klick.',
     '%0:s auf r%1:s festschreiben?%3:sAtlas ändert svn:externals in „%2:s“ nur in der Arbeitskopie; committen musst du selbst.',
     'Atlas: %s auf r%s festgeschrieben (svn:externals geändert, nicht committet).',
     'Atlas: Festschreiben von %s gescheitert: %s.',
     'Atlas: %s aktualisiert.',
     'Atlas: %s ist aktuell.',
     'Atlas: Aktualisieren von %s gescheitert: %s.',
     'Arbeitskopien: Das Projekt liegt in keiner Arbeitskopie von Git oder SVN.'),
    ('Working copies – %s',
     'Working copy',
     'Repository path',
     'Revision',
     'Changed',
     'New on the server',
     '%s · pinned',
     'loading …',
     'checking …',
     'on click',
     'other repository: %s',
     'Check server',
     'Update (with externals)',
     'Update %s only',
     'Close',
     'Update',
     'Update only this one',
     'Pin revision …',
     'Open folder',
     'Double-click opens the folder. “New on the server” asks the server only on click.',
     'Pin %0:s to r%1:s?%3:sAtlas changes svn:externals in “%2:s” in the working copy only; you commit it yourself.',
     'Atlas: %s pinned to r%s (svn:externals changed, not committed).',
     'Atlas: pinning %s failed: %s.',
     'Atlas: %s updated.',
     'Atlas: %s is up to date.',
     'Atlas: updating %s failed: %s.',
     'Working copies: the project is not in a Git or SVN working copy.'));

{ TAtlasVcsWorkingCopiesTexts }

class function TAtlasVcsWorkingCopiesTexts.Text(AId: TAtlasVcsWorkingCopiesTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasVcsWorkingCopiesTexts.Fmt(AId: TAtlasVcsWorkingCopiesTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
