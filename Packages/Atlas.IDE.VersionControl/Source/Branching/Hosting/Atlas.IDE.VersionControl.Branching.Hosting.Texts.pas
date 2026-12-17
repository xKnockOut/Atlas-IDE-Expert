/// <summary>Ansichtstexte von „Branch anlegen“ auf Deutsch und Englisch.</summary>
/// <remarks>
/// Ansichtstexte von „Branch anlegen“ (#1288, #1905) auf Deutsch und Englisch. Die Sprache bestimmt Base
/// (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.VersionControl.Branching.Hosting.Texts;

interface

{$SCOPEDENUMS ON}

type
  TAtlasVcsBranchingTextId = (
    VcsBranchTitle, VcsBranchNeverAsk, VcsBranchCreate, VcsBranchName, VcsBranchBase, VcsBranchMessage,
    VcsBranchExternals, VcsBranchExternalsKept, VcsBranchWhatHappens, VcsBranchServerHint, VcsBranchBaseRemote,
    VcsBranchBaseLocal, VcsBranchBaseHead, VcsBranchBaseHeadRevision, VcsBranchBaseWorkingCopy,
    VcsBranchBaseDetached, VcsBranchBaseCurrent, VcsBranchOnServer, VcsBranchNameMissing, VcsBranchNameInvalid,
    VcsBranchNoWorkingCopy, VcsBranchLoading, VcsBranchHeadUnknown, VcsBranchNoBase, VcsBranchProgress,
    VcsBranchStepFailed, VcsBranchFailed, VcsBranchServerDone, VcsBranchNoVcs, VcsBranchExists, VcsBranchCreated,
    VcsBranchLocation, VcsBranchLocationMissing, VcsBranchLocationInvalid, VcsBranchAfter, VcsBranchAfterSwitch,
    VcsBranchAfterCheckout, VcsBranchAfterNone, VcsBranchFolder, VcsBranchMixed, VcsBranchCheckedOut,
    VcsBranchOpenCheckout, VcsBranchExternalsCount, VcsBranchExternalsFolder, VcsBranchExternalsSource,
    VcsBranchExternalsInBranch, VcsBranchExternalPin, VcsBranchExternalKeep, VcsBranchExternalBranch,
    VcsBranchExternalFixed, VcsBranchExternalsChoose, VcsBranchIndexRebuild, VcsBranchGit, VcsBranchFetch,
    VcsBranchPush, VcsBranchPushLater, VcsBranchPushNow, VcsBranchUncommitted, VcsBranchUncommittedCount,
    VcsBranchCarry, VcsBranchStash, VcsBranchUncommittedChoose, VcsBranchPlace, VcsBranchPlaceSwitch,
    VcsBranchPlaceWorktree, VcsBranchFolderExists, VcsBranchFolderInvalid, VcsBranchFetchFailedAsk,
    VcsBranchUncommittedAsk, VcsBranchStashShort, VcsBranchWorktreeOpen, SettingsVcsServerLoginNeeded,
    SettingsVcsServerUnreachable, SettingsVcsServerToolMissing);

  TAtlasVcsBranchingTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasVcsBranchingTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasVcsBranchingTextId; const AArgs: array of const): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasVcsBranchingTextId] of string = (
    ('Branch anlegen',
     'Nicht mehr fragen, Vorgaben verwenden',
     'Anlegen',
     'Name',
     'Basis',
     'Nachricht',
     'Externals',
     'Die Arbeitskopie hat svn:externals. Sie werden unverändert mitkopiert und zeigen weiter auf ihre bisherigen Ziele.',
     'Was passiert',
     'Schritte „auf dem Server“ sind sofort für alle sichtbar; scheitert ein späterer Schritt, nimmt Atlas sie nicht zurück.',
     '%s/%s (Stand des letzten Abrufs)',
     '%s (lokal)',
     '%s @ HEAD',
     '%s @ HEAD (r%s)',
     '%s @ r%s (Revision der Arbeitskopie)',
     'aktueller Stand (HEAD)',
     'aktueller Branch %s',
     '← auf dem Server',
     'Bitte einen Namen eingeben.',
     'Ungültiger Name: keine Leer- oder Steuerzeichen, kein „..“, „~“, „^“, „:“, „?“, „*“, „[“ oder „\“, nicht mit „-“, „/“ oder „.“ beginnen, nicht mit „/“, „.“ oder „.lock“ enden.',
     'Keine Arbeitskopie für Git oder SVN gefunden (%s).',
     'HEAD-Revision wird ermittelt …',
     'HEAD-Revision nicht ermittelt (%s); kopiert wird der Stand beim Anlegen.',
     'Keine Basis gefunden: Den Hauptbranch gibt es weder lokal noch auf origin.',
     'Branch anlegen %d/%d: %s',
     'Branch anlegen: Schritt %d (%s) gescheitert: %s.',
     'Branch anlegen gescheitert: %s.',
     'Bereits auf dem Server ausgeführt (nicht zurückgenommen): %s.',
     'Branch anlegen: Das Projekt liegt in keiner Arbeitskopie von Git oder SVN.',
     'Branch anlegen: %s gibt es schon; nichts angelegt.',
     'Branch %s von %s angelegt, die Arbeitskopie steht darauf.',
     'Ablageort',
     'Kein erkennbares Layout (trunk, branches, tags): bitte den Ort mit ^/ angeben.',
     'Der Ort muss mit ^/ beginnen und darf keine Leerzeichen, „..“ oder „//“ enthalten.',
     'Danach',
     'Arbeitskopie umschalten (switch)',
     'Frisch auschecken in eigenen Ordner',
     'Nur anlegen',
     'Ordner',
     'Die Arbeitskopie hat mehrere Revisionen; „Revision der Arbeitskopie“ kopiert die höchste (r%s).',
     'Branch ausgecheckt nach %s; die bisherige Arbeitskopie bleibt unverändert.',
     'Branch ausgecheckt nach %1:s.%2:s%0:s dort öffnen?',
     'Externals (%d)',
     'Ordner',
     'Quelle',
     'Im Branch',
     'festschreiben (r%s)',
     'unverändert',
     'mitverzweigen',
     'bleibt r%s',
     'Bitte für jedes External wählen, was im Branch passiert.',
     'Die Externals im Branch haben sich geändert: Atlas baut den Index neu auf.',
     'Git',
     'Vorher vom Server abrufen (git fetch %s %s)',
     'Auf den Server',
     'Beim ersten Push',
     'Sofort pushen und verfolgen (push -u)',
     'Offene Änderungen',
     '%d geänderte Dateien in der Arbeitskopie',
     'Mitnehmen',
     'Vorher beiseitelegen (stash)',
     'Offene Änderungen: bitte „Mitnehmen“ oder „Vorher beiseitelegen“ wählen.',
     'Ablage',
     'In dieser Arbeitskopie umschalten',
     'Eigener Ordner (git worktree)',
     'Den Ordner %s gibt es schon; bitte einen anderen wählen.',
     'Bitte einen vollständigen Ordner angeben.',
     'Abruf von %s gescheitert: %s.%sVom lokalen Stand abzweigen (%s)?',
     '%d geänderte Dateien in der Arbeitskopie. Beim Anlegen von %s mitnehmen oder vorher beiseitelegen (stash „Atlas: vor %s“)?',
     'Beiseitelegen',
     'Branch %s liegt im neuen Ordner %s; die bisherige Arbeitskopie bleibt unverändert.%s%s von dort öffnen?',
     'Anmeldung nötig',
     'nicht erreichbar',
     'Programm fehlt'),
    ('Create branch',
     'Don''t ask again, use the defaults',
     'Create',
     'Name',
     'Base',
     'Message',
     'Externals',
     'The working copy has svn:externals. They are copied unchanged and keep pointing to their current targets.',
     'What happens',
     'Steps marked “on the server” are visible to everyone at once; if a later step fails, Atlas does not undo them.',
     '%s/%s (as of the last fetch)',
     '%s (local)',
     '%s @ HEAD',
     '%s @ HEAD (r%s)',
     '%s @ r%s (working copy revision)',
     'current state (HEAD)',
     'current branch %s',
     '← on the server',
     'Please enter a name.',
     'Invalid name: no spaces or control characters, no “..”, “~”, “^”, “:”, “?”, “*”, “[” or “\”, must not start with “-”, “/” or “.”, must not end with “/”, “.” or “.lock”.',
     'No Git or SVN working copy found (%s).',
     'Determining the HEAD revision …',
     'HEAD revision not determined (%s); the state at creation time is copied.',
     'No base found: the main branch exists neither locally nor on origin.',
     'Create branch %d/%d: %s',
     'Create branch: step %d (%s) failed: %s.',
     'Creating the branch failed: %s.',
     'Already done on the server (not undone): %s.',
     'Create branch: the project is not in a Git or SVN working copy.',
     'Create branch: %s already exists; nothing created.',
     'Branch %s created from %s, the working copy is on it.',
     'Location',
     'No recognisable layout (trunk, branches, tags): please enter the location starting with ^/.',
     'The location must start with ^/ and must not contain spaces, “..” or “//”.',
     'Then',
     'Switch the working copy (switch)',
     'Fresh checkout into its own folder',
     'Create only',
     'Folder',
     'The working copy has mixed revisions; “working copy revision” copies the highest (r%s).',
     'Branch checked out to %s; the previous working copy stays unchanged.',
     'Branch checked out to %1:s.%2:s Open %0:s there?',
     'Externals (%d)',
     'Folder',
     'Source',
     'In the branch',
     'pin (r%s)',
     'unchanged',
     'branch along',
     'stays r%s',
     'Please choose for each external what happens in the branch.',
     'The externals in the branch have changed: Atlas rebuilds the index.',
     'Git',
     'Fetch from the server first (git fetch %s %s)',
     'To the server',
     'On the first push',
     'Push and track now (push -u)',
     'Changes',
     '%d changed files in the working copy',
     'Carry over',
     'Stash first',
     'Changes: please choose “Carry over” or “Stash first”.',
     'Location',
     'Switch this working copy',
     'Own folder (git worktree)',
     'The folder %s already exists; please choose another one.',
     'Please enter a full folder path.',
     'Fetching from %s failed: %s.%sBranch from the local state (%s)?',
     '%d changed files in the working copy. Carry them over to %s or stash them first (stash “Atlas: vor %s”)?',
     'Stash',
     'Branch %s is in the new folder %s; the previous working copy is unchanged.%sOpen %s from there?',
     'sign-in needed',
     'not reachable',
     'program missing'));

{ TAtlasVcsBranchingTexts }

class function TAtlasVcsBranchingTexts.Text(AId: TAtlasVcsBranchingTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasVcsBranchingTexts.Fmt(AId: TAtlasVcsBranchingTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

end.
