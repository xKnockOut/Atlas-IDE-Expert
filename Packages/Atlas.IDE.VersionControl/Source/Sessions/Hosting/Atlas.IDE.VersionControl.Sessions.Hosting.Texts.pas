/// <summary>Texte der Arbeitssitzung je Branch auf Deutsch und Englisch: Hinweis, Knöpfe und Meldungen.</summary>
/// <remarks>
/// Texte der Arbeitssitzung je Branch (#513). Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest
/// sie neu.</remarks>
unit Atlas.IDE.VersionControl.Sessions.Hosting.Texts;

interface

uses
  Atlas.IDE.VersionControl.Sessions.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Kennungen der Texte.</summary>
  TAtlasBranchSessionTextId = (
    Title, ActionRestore, ActionLater, ActionAlways, OneFile, Files, Offer, Skipped, Saved, NotSaved, Restored,
    NoBranch, NothingOpen, NoSession, AllGone);

  /// <summary>Texte der Arbeitssitzung je Branch.</summary>
  TAtlasBranchSessionTexts = class
  public
    /// <summary>Text AId in der eingestellten Sprache.</summary>
    class function Text(AId: TAtlasBranchSessionTextId): string; static;
    /// <summary>Text mit Platzhaltern wie Format.</summary>
    class function Fmt(AId: TAtlasBranchSessionTextId; const AArgs: array of const): string; static;
    /// <summary>ANews als Satz für Hinweis und Meldungsansicht.</summary>
    class function NewsText(const ANews: TAtlasBranchSessionNews): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasBranchSessionTextId] of string = (
    ('Sitzung je Branch',
     'Wiederherstellen',
     'Nicht jetzt',
     'Immer automatisch',
     '1 Datei',
     '%d Dateien',
     'Zu „%s“ ist eine Sitzung gespeichert: %s. Wiederherstellen öffnet sie und schließt andere unveränderte Dateien.',
     'In diesem Branch nicht vorhanden: %s.',
     'Sitzung für „%s“ gespeichert: %s.',
     'Die Sitzung für „%s“ lässt sich nicht speichern. Einzelheiten stehen im Protokoll.',
     'Sitzung für „%s“ wiederhergestellt: %s.',
     'Zur geöffneten Projektgruppe ist kein Branch bekannt: Es gibt keine Arbeitskopie, oder der HEAD ist losgelöst.',
     'Es ist keine Datei offen, die Atlas für diesen Branch speichern könnte.',
     'Für „%s“ ist keine Sitzung gespeichert.',
     'Von der Sitzung für „%s“ gibt es in diesem Branch keine Datei mehr.'),
    ('Session per branch',
     'Restore',
     'Not now',
     'Always automatically',
     '1 file',
     '%d files',
     'A session is saved for "%s": %s. Restoring opens it and closes other unmodified files.',
     'Not in this branch: %s.',
     'Session for "%s" saved: %s.',
     'The session for "%s" cannot be saved. The log has the details.',
     'Session for "%s" restored: %s.',
     'No branch is known for the open project group: there is no working copy, or the HEAD is detached.',
     'No file is open that Atlas could save for this branch.',
     'No session is saved for "%s".',
     'No file of the session for "%s" exists in this branch any more.'));

/// <summary>„1 Datei“ oder „n Dateien“.</summary>
function FilesText(ACount: Integer): string;
begin
  if ACount = 1 then
  begin
    Result := TAtlasBranchSessionTexts.Text(TAtlasBranchSessionTextId.OneFile);
  end
  else
  begin
    Result := TAtlasBranchSessionTexts.Fmt(TAtlasBranchSessionTextId.Files, [ACount]);
  end;
end;

/// <summary>Text zur Nachricht ANews; Platzhalter noch offen.</summary>
function NewsId(const ANews: TAtlasBranchSessionNews): TAtlasBranchSessionTextId;
const
  cIds: array[TAtlasBranchSessionNewsKind] of TAtlasBranchSessionTextId = (
    TAtlasBranchSessionTextId.Offer, TAtlasBranchSessionTextId.Saved, TAtlasBranchSessionTextId.NotSaved,
    TAtlasBranchSessionTextId.Restored, TAtlasBranchSessionTextId.NoBranch, TAtlasBranchSessionTextId.NothingOpen,
    TAtlasBranchSessionTextId.NoSession);
begin
  Result := cIds[ANews.Kind];
  if (ANews.Kind = TAtlasBranchSessionNewsKind.NoSession) and (ANews.Missing > 0) then
  begin
    Result := TAtlasBranchSessionTextId.AllGone;
  end;
end;

{ TAtlasBranchSessionTexts }

class function TAtlasBranchSessionTexts.Text(AId: TAtlasBranchSessionTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasBranchSessionTexts.Fmt(AId: TAtlasBranchSessionTextId; const AArgs: array of const): string;
begin
  Result := Format(cTexts[TAtlasStrings.Language, AId], AArgs);
end;

class function TAtlasBranchSessionTexts.NewsText(const ANews: TAtlasBranchSessionNews): string;
begin
  Result := Fmt(NewsId(ANews), [ANews.Branch, FilesText(ANews.Files)]);
  if (ANews.Files > 0) and (ANews.Missing > 0) then
  begin
    Result := Result + ' ' + Fmt(TAtlasBranchSessionTextId.Skipped, [FilesText(ANews.Missing)]);
  end;
end;

end.
