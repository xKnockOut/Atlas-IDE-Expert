/// <summary>„Klasse herauslösen“: gewählte Felder, Methoden und Properties wandern in eine neue Klasse, die die alte
/// als Feld besitzt.</summary>
/// <remarks>
/// „Klasse herauslösen“ (#2151): Gewählte Felder, Methoden und Properties einer
/// Klasse wandern in eine neue, eigenständige Klasse, die die alte als Feld
/// besitzt (Komposition statt Vererbung). Die neue Klasse entsteht direkt über
/// der alten in derselben Unit; eine neue Unit macht daraus
/// Editing.Internals.ExtractClass.Protocol über „Klasse verschieben“.
///
///   - Kandidaten: private Felder, Methoden mit Rumpf ohne virtual/dynamic/
///     override/message, ohne inherited und ohne Self allein (Self.X geht),
///     Properties ohne Index und Array; nie published oder class-Mitglieder.
///   - Vorauswahl: ab dem Mitglied an der Stelle alle Methoden und Properties,
///     die nur gewählte Mitglieder benutzen; wer auch andere benutzt, bekommt
///     den Hinweis „nutzt auch …“.
///   - Weiterleitung: Methoden und Properties, die außerhalb der Klasse zu
///     sehen sind (protected, public) oder in der Unit über „.Name“ benutzt
///     werden, bleiben in der alten Klasse; der Rumpf ruft FTeil.Name auf, eine
///     Property mit Feldzugriff bekommt GetName/SetName. So ändert sich kein
///     Aufrufer.
///   - Die übrigen Rümpfe der alten Klasse greifen über FTeil. zu.
///   - Erzeugen in jedem Konstruktor direkt hinter inherited (ohne einen: ein
///     neuer Create bzw. AfterConstruction), Freigeben im Destruktor vor
///     inherited (refactoring.freeFieldsStyle). Freigaben gewählter Felder
///     wandern in einen Destruktor der neuen Klasse.
///   - Aufrufer umschreiben (RewriteCallers): Statt Weiterleitungen bekommt die
///     alte Klasse eine öffentliche Property (FAdresse → Adresse), die von außen
///     sichtbaren Mitglieder wandern mit und werden in der neuen Klasse public.
///     Die Aufrufer schreibt Editing.Internals.ExtractClass.Protocol über die
///     Referenzsuche um, bevor der Plan rechnet; Mitglieder mit Stellen, die
///     sich nicht sicher umschreiben lassen, stehen in Keep und bleiben
///     Weiterleitungen.
///
/// Gerechnet wird in Schritten (Änderungen anwenden, neu parsen): erst die
/// alte Klasse und ihre Rümpfe ändern, dann Feld und neue Mitglieder einfügen,
/// dann Erzeugen und Freigeben, zuletzt die neue Klasse und ihre Rümpfe.
///
/// Teile (#3096): .Candidates (Vorauswahl), .Checks (Prüfung), .Builder (neuer Text), .Shared (Texte und
/// Hilfen).</remarks>
unit Editing.Internals.ExtractClass;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.ClassLayout,
  Editing.Internals.ExtractInterface,
  Editing.Internals.ExtractClass.Types;

type
  // Die Records stehen in Editing.Internals.ExtractClass.Types, damit die Teile die Einstiegs-Unit nicht brauchen
  // (#3096).
  TExtractClassCandidate = Editing.Internals.ExtractClass.Types.TExtractClassCandidate;
  TExtractClassInfo = Editing.Internals.ExtractClass.Types.TExtractClassInfo;
  TExtractClassRequest = Editing.Internals.ExtractClass.Types.TExtractClassRequest;
  TExtractClassPlan = Editing.Internals.ExtractClass.Types.TExtractClassPlan;

  TExtractClass = class
  public const
    cKind = 'refactor.extract';
  public
    /// <summary>Klasse, deren Kopf oder Rumpf ALine enthält; nil ohne.</summary>
    class function ClassAt(ATree: TSyntaxTree; ALine: Integer): TSyntaxNode; static;
    /// <summary>Kandidaten, Vorauswahl ab dem Mitglied auf ASource.Line und Namensvorschläge; False mit Grund
    /// ohne Klasse, bei generischer Klasse oder ohne wählbare Mitglieder.</summary>
    class function Prepare(const ASource: TClassSource; const ANameInUse: TNameInUse; out AInfo: TExtractClassInfo;
      out AReason: string): Boolean; static;
    /// <summary>Name der Property auf das Feld AField: ohne führendes F vor einem Großbuchstaben, sonst mit
    /// angehängtem „Part“.</summary>
    class function AccessorOf(const AField: string): string; static;
    /// <summary>Mitglieder (Ids), die ohne RewriteCallers Weiterleitungen würden: Methoden und Properties unter
    /// AMembers, die außerhalb der Klasse zu sehen sind oder in der Unit über „.Name“ benutzt werden.</summary>
    class function SeenOutside(ALayout: TClassLayout; const AMembers: TArray<Integer>): TArray<Integer>; static;
    /// <summary>Neuer Text der Unit für ARequest; False mit Grund.</summary>
    class function Plan(const ASource: TClassSource; const ARequest: TExtractClassRequest;
      const ANameInUse: TNameInUse; out APlan: TExtractClassPlan; out AReason: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Editing.Internals.ExtractClass.Shared,
  Editing.Internals.ExtractClass.Candidates,
  Editing.Internals.ExtractClass.Builder,
  Atlas.Common.Localization.Texts;

{ TExtractClass }

class function TExtractClass.ClassAt(ATree: TSyntaxTree; ALine: Integer): TSyntaxNode;
begin
  Result := TClassLayout.DeclAt(ATree, ALine, True);
end;

class function TExtractClass.Prepare(const ASource: TClassSource; const ANameInUse: TNameInUse;
  out AInfo: TExtractClassInfo; out AReason: string): Boolean;
var
  mDecl: TSyntaxNode;
  mLayout: TClassLayout;
  mSeed: Integer;
begin
  AInfo := Default(TExtractClassInfo);
  AReason := '';
  mDecl := ClassAt(ASource.Tree, ASource.Line);
  if mDecl = nil then
  begin
    Exit(Fail(cTexts[TEditingExtractClassText.NoClass].Text, AReason));
  end;
  mLayout := TClassLayout.Read(ASource.Tree, ASource.Text, mDecl);
  try
    AInfo.ClassName := mLayout.Name;
    if mLayout.GenericParams <> '' then
    begin
      Exit(Fail(cTexts[TEditingExtractClassText.GenericClass].Text, AReason));
    end;
    AInfo.Candidates := CandidatesOf(mLayout);
    if not HasEnabled(AInfo.Candidates) then
    begin
      Exit(Fail(cTexts[TEditingExtractClassText.NoCandidates].Fmt([mLayout.Name]), AReason));
    end;
    mSeed := mLayout.MemberAtLine(ASource.Line);
    if (mSeed >= 0) and not IsEnabled(AInfo.Candidates, mSeed) then
    begin
      mSeed := -1;
    end;
    SuggestNames(mLayout, mSeed, ANameInUse, AInfo);
    FillChecks(mLayout, mSeed, AInfo);
  finally
    mLayout.Free;
  end;
  Result := True;
end;

class function TExtractClass.Plan(const ASource: TClassSource; const ARequest: TExtractClassRequest;
  const ANameInUse: TNameInUse; out APlan: TExtractClassPlan; out AReason: string): Boolean;
var
  mInfo: TExtractClassInfo;
  mLayout: TClassLayout;
  mBuilder: TClassExtractionBuilder;
begin
  APlan := Default(TExtractClassPlan);
  if not Prepare(ASource, nil, mInfo, AReason) then
  begin
    Exit(False);
  end;
  mLayout := TClassLayout.Read(ASource.Tree, ASource.Text, ClassAt(ASource.Tree, ASource.Line));
  try
    mBuilder := TClassExtractionBuilder.Create(mLayout, ARequest);
    try
      AReason := mBuilder.Check(mInfo.Candidates, ANameInUse);
      if AReason = '' then
      begin
        AReason := mBuilder.Build(APlan);
      end;
    finally
      mBuilder.Free;
    end;
  finally
    mLayout.Free;
  end;
  Result := AReason = '';
end;

class function TExtractClass.AccessorOf(const AField: string): string;
begin
  Result := AccessorName(AField);
end;

class function TExtractClass.SeenOutside(ALayout: TClassLayout; const AMembers: TArray<Integer>): TArray<Integer>;
var
  mId: Integer;
begin
  Result := nil;
  for mId in AMembers do
  begin
    if (mId >= 0) and (mId <= High(ALayout.Members)) and SeenFromOutside(ALayout, mId) then
    begin
      Result := Result + [mId];
    end;
  end;
end;

end.
