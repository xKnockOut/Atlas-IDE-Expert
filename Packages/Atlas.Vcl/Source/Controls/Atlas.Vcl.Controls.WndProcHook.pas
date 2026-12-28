/// <summary>Hängt sich in die WindowProc eines Steuerelements und hängt sich nur aus, wenn die Kette noch intakt ist
/// (#1976).</summary>
/// <remarks>
/// Eingehängte Fensterprozedur (WindowProc) eines Steuerelements mit
/// Kettenprüfung beim Aushängen (#1976).
/// - Create merkt die bisherige WindowProc und setzt WndProc des Hakens davor.
///   Der Handler des Besitzers ruft CallOld, um die Nachricht weiterzugeben.
/// - Release setzt die gemerkte Prozedur nur zurück, wenn die aktuelle noch
///   die des Hakens ist. Hat sich danach eine andere Erweiterung eingehängt,
///   bliebe sie sonst ausgeschnitten und stellte später einen Zeiger auf einen
///   freigegebenen Haken wieder her (Zugriffsverletzung beim Schließen). Dann
///   bleibt der Haken als reiner Durchreicher in ihrer Kette.
/// - Unhook gibt den Haken frei oder legt einen Durchreicher bis zum Entladen
///   des Packages beiseite. OrphanCount zählt diese Fälle: Nach dem Entladen
///   zeigte die fremde Kette auf entladenen Code. Deshalb kennzeichnet Unhook
///   das Package dann als „Entladen ohne Neustart nicht sicher“
///   (TAtlasUnloadSafety, #1978): Es bleibt im Speicher, Protokoll und
///   Diagnose nennen den Grund, und die IDE bittet um einen Neustart.
/// Nur im Hauptthread.</remarks>
unit Atlas.Vcl.Controls.WndProcHook;

interface

uses
  Winapi.Messages,
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Atlas.Text.TestSeam;

type
  TAtlasWndProcHook = class
  private
    FControl: TControl;
    FHandler: TWndMethod;
    FOld: TWndMethod;
    FActive: Boolean;
    class var FOrphans: TObjectList<TAtlasWndProcHook>;
  public
    /// <summary>AHandler vor die aktuelle WindowProc von AControl setzen.</summary>
    constructor Create(AControl: TControl; const AHandler: TWndMethod);
    /// <summary>Gibt beim Entladen des Packages die beiseitegelegten Haken frei, die in fremden Ketten verblieben
    /// sind.</summary>
    class destructor Destroy;
    /// <summary>In der Kette von AControl: Handler des Besitzers, nach Release nur noch die gemerkte Prozedur.
    /// </summary>
    procedure WndProc(var AMessage: TMessage);
    /// <summary>Nachricht an die beim Einhängen gemerkte Prozedur weitergeben.</summary>
    procedure CallOld(var AMessage: TMessage);
    /// <summary>Aushängen; True, wenn die gemerkte Prozedur wieder gilt und der Haken frei ist. False: Eine fremde
    /// WindowProc liegt darüber, der Haken reicht ab jetzt nur durch und darf nicht freigegeben werden, solange das
    /// Steuerelement lebt.</summary>
    function Release: Boolean;
    /// <summary>AHook aushängen und freigeben oder als Durchreicher bis zum Entladen behalten; AHook ist danach nil.
    /// True, wenn sauber ausgehängt; nichts bei nil.</summary>
    class function Unhook(var AHook: TAtlasWndProcHook): Boolean; static;
    /// <summary>Wie Unhook, ohne das Steuerelement anzufassen: Es ist schon freigegeben.</summary>
    class procedure Forget(var AHook: TAtlasWndProcHook); static;
    /// <summary>Haken, die in einer fremden Kette verblieben sind (Entladen ohne Neustart nicht sicher).</summary>
    class function OrphanCount: Integer; static;
    /// <summary>Nur für Tests, nachdem die Steuerelemente freigegeben sind: beiseitegelegte Haken freigeben.</summary>
    [TestSeam]
    class procedure ForgetOrphansForTests; static;
    /// <summary>Handler des Besitzers wird noch gerufen.</summary>
    property Active: Boolean read FActive;
    /// <summary>Steuerelement, in dessen WindowProc der Haken hängt; nicht im Besitz des Hakens.</summary>
    property Control: TControl read FControl;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.UnloadSafety;

const
  // Grund im Diagnoselog, nicht übersetzt.
  cForeignChainReason = 'window procedure hook of %s stays in a foreign chain';

function SameMethod(const ALeft, ARight: TMethod): Boolean;
begin
  Result := (ALeft.Code = ARight.Code) and (ALeft.Data = ARight.Data);
end;

{ TAtlasWndProcHook }

class destructor TAtlasWndProcHook.Destroy;
begin
  FreeAndNil(FOrphans);
end;

constructor TAtlasWndProcHook.Create(AControl: TControl; const AHandler: TWndMethod);
begin
  inherited Create;
  FControl := AControl;
  FHandler := AHandler;
  FOld := AControl.WindowProc;
  FActive := True;
  AControl.WindowProc := WndProc;
end;

procedure TAtlasWndProcHook.WndProc(var AMessage: TMessage);
begin
  if FActive and Assigned(FHandler) then
  begin
    FHandler(AMessage);
  end
  else
  begin
    CallOld(AMessage);
  end;
end;

procedure TAtlasWndProcHook.CallOld(var AMessage: TMessage);
begin
  if Assigned(FOld) then
  begin
    FOld(AMessage);
  end;
end;

function TAtlasWndProcHook.Release: Boolean;
var
  mOwn, mCurrent: TWndMethod;
begin
  FActive := False;
  FHandler := nil;
  mOwn := WndProc;
  mCurrent := FControl.WindowProc;
  Result := SameMethod(TMethod(mCurrent), TMethod(mOwn));
  if Result then
  begin
    FControl.WindowProc := FOld;
  end;
end;

class function TAtlasWndProcHook.Unhook(var AHook: TAtlasWndProcHook): Boolean;
var
  mHook: TAtlasWndProcHook;
begin
  Result := True;
  mHook := AHook;
  AHook := nil;
  if mHook = nil then
  begin
    Exit;
  end;
  Result := mHook.Release;
  if Result then
  begin
    mHook.Free;
    Exit;
  end;
  // Noch in fremder Kette: Das Steuerelement ruft WndProc weiter auf.
  if FOrphans = nil then
  begin
    FOrphans := TObjectList<TAtlasWndProcHook>.Create(True);
  end;
  FOrphans.Add(mHook);
  TAtlasUnloadSafety.MarkUnsafe(HInstance, Format(cForeignChainReason, [mHook.Control.ClassName]));
end;

class procedure TAtlasWndProcHook.Forget(var AHook: TAtlasWndProcHook);
begin
  FreeAndNil(AHook);
end;

class function TAtlasWndProcHook.OrphanCount: Integer;
begin
  Result := 0;
  if FOrphans <> nil then
  begin
    Result := FOrphans.Count;
  end;
end;

class procedure TAtlasWndProcHook.ForgetOrphansForTests;
begin
  FreeAndNil(FOrphans);
end;

end.
