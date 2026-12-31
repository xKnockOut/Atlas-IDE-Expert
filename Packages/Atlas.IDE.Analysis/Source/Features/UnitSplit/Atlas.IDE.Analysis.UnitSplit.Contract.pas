/// <summary>Vertrag des Fensters „Unit aufteilen“: Gruppen, Deklarationen, uses, IAtlasUnitSplitProtocol und
/// Dienste.</summary>
/// <remarks>
/// Vertrag des Fensters „Unit aufteilen“ (#2154, Stufe 2): Gruppen, Deklarationen und uses aus der Antwort von
/// atlas.server.splitUnit, die Regeln für Änderungen des Benutzers (IAtlasUnitSplitProtocol) und die Dienste, die die
/// Shell hereinreicht. Das Fenster sieht nur diese Unit; IAtlasUnitSplitProtocol stellt die Shell bereit
/// (Atlas.IDE.Analysis.UnitSplit.Providers.Protocol).</remarks>
unit Atlas.IDE.Analysis.UnitSplit.Contract;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.CodeEdits;

const
  /// <summary>Befehl des Servers: Vorschlag bzw. Zuordnung durchrechnen.</summary>
  cAtlasUnitSplitCommand = 'atlas.server.splitUnit';
  /// <summary>Befehl des Servers: WorkspaceEdit zur Zuordnung.</summary>
  cAtlasUnitSplitApplyCommand = 'atlas.server.splitUnit.apply';

type
{$SCOPEDENUMS ON}
  /// <summary>Erster Grund, warum sich die Zuordnung nicht anwenden lässt; None = in Ordnung.</summary>
  TAtlasUnitSplitProblem = (None, Single, EmptyName, BadName, DuplicateName, KeeperRenamed, Cycle);
{$SCOPEDENUMS OFF}

  /// <summary>Deklaration oberster Ebene (Knoten der Analyse).</summary>
  TAtlasUnitSplitDeclaration = record
    Name: string;
    Lines: Integer;
    InInterface: Boolean;
    IsType: Boolean;
  end;

  /// <summary>uses einer Gruppe auf eine andere.</summary>
  TAtlasUnitSplitUse = record
    UnitName: string;
    InInterface: Boolean;
    Names: TArray<string>;
  end;

  TAtlasUnitSplitGroup = record
    UnitName: string;
    /// <summary>Behält den Namen der Ausgangsunit.</summary>
    Keeps: Boolean;
    /// <summary>Gemeinsam genutzte Deklarationen (Name endet auf .Internals).</summary>
    Shared: Boolean;
    /// <summary>Liegt auf einem Zyklus aus uses im interface.</summary>
    OnCycle: Boolean;
    Lines: Integer;
    Members: TArray<string>;
    /// <summary>Deklarationen aus dem implementation-Teil, die ins interface kommen.</summary>
    ToInterface: TArray<string>;
    Uses_: TArray<TAtlasUnitSplitUse>;
  end;

  TAtlasUnitSplitModel = record
    UnitName: string;
    Lines: Integer;
    MaxLines: Integer;
    Declarations: TArray<TAtlasUnitSplitDeclaration>;
    Groups: TArray<TAtlasUnitSplitGroup>;
    /// <summary>Private oder protected Mitglieder, die eine andere Gruppe braucht (TFoo.Bar).</summary>
    MemberVisibility: TArray<string>;
    /// <summary>Deklarationen, die viele Gruppen brauchen.</summary>
    WidelyUsed: TArray<string>;
    /// <summary>Nummer der Gruppe mit dem Mitglied AName; -1 ohne.</summary>
    function GroupOf(const AName: string): Integer;
    /// <summary>Zeilen der Deklaration AName; 0 ohne.</summary>
    function LinesOf(const AName: string): Integer;
  end;

  /// <summary>Argumente, Antworten und Änderungen des Benutzers an der Zuordnung.</summary>
  IAtlasUnitSplitProtocol = interface
    ['{0E7B3D52-6A1C-4F8E-9B27-5C3D8E1F4A60}']
    /// <summary>[uri] (Vorschlag) bzw. [uri, {"groups": [{"unit", "members"}]}] mit den Gruppen von AModel.
    /// </summary>
    function Arguments(const AUri: string; const AModel: TAtlasUnitSplitModel; AWithGroups: Boolean): string;
    /// <summary>Antwort von atlas.server.splitUnit lesen; False bei unlesbarer Antwort.</summary>
    function Parse(const AAnswer: string; out AModel: TAtlasUnitSplitModel): Boolean;
    /// <summary>Mitglied AName in die Gruppe AGroup verschieben; Gruppen ohne Mitglieder bleiben.</summary>
    procedure MoveMember(var AModel: TAtlasUnitSplitModel; const AName: string; AGroup: Integer);
    /// <summary>Neue leere Gruppe mit einem freien Namen; ihre Nummer.</summary>
    function AddGroup(var AModel: TAtlasUnitSplitModel): Integer;
    /// <summary>Gruppe AGroup umbenennen (getrimmt).</summary>
    procedure RenameGroup(var AModel: TAtlasUnitSplitModel; AGroup: Integer; const AUnitName: string);
    /// <summary>Erster Grund gegen das Anwenden; AGroup = betroffene Gruppe oder -1.</summary>
    function Problem(const AModel: TAtlasUnitSplitModel; out AGroup: Integer): TAtlasUnitSplitProblem;
  end;

  /// <summary>Befehl des Servers im Hintergrund; ADone bekommt die Antwort ('' bei Fehler oder Zeitlimit) im
  /// Hauptthread. False = nicht gestartet (kein Server).</summary>
  TAtlasUnitSplitRun = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;

  /// <summary>Datei der Unit im Editor; '' ohne.</summary>
  TAtlasUnitSplitActiveFile = reference to function: string;

  /// <summary>Dienste von Base und Protokoll; die Shell setzt sie und nimmt sie beim Abmelden zurück.</summary>
  TAtlasUnitSplitServices = record
    Run: TAtlasUnitSplitRun;
    Protocol: IAtlasUnitSplitProtocol;
    /// <summary>Änderungen am Code (Vorschau, ein Rückgängig-Schritt); nil, wenn Base sie nicht anbietet.</summary>
    CodeEdits: IAtlasCodeEdits;
    ActiveFile: TAtlasUnitSplitActiveFile;
    /// <summary>Zeile in der Meldungsansicht.</summary>
    Message: TProc<string>;
  end;

implementation

{ TAtlasUnitSplitModel }

function TAtlasUnitSplitModel.GroupOf(const AName: string): Integer;
var
  mGroup: Integer;
  mName: string;
begin
  for mGroup := 0 to High(Groups) do
  begin
    for mName in Groups[mGroup].Members do
    begin
      if SameText(mName, AName) then
      begin
        Exit(mGroup);
      end;
    end;
  end;
  Result := -1;
end;

function TAtlasUnitSplitModel.LinesOf(const AName: string): Integer;
var
  mDeclaration: TAtlasUnitSplitDeclaration;
begin
  for mDeclaration in Declarations do
  begin
    if SameText(mDeclaration.Name, AName) then
    begin
      Exit(mDeclaration.Lines);
    end;
  end;
  Result := 0;
end;

end.
