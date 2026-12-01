//
//  Database.m
//  auRevoir
//
//  Created by Patrick Wardle on 5/10/18.
//  Copyright © 2018 Objective-See. All rights reserved.
//

#import "Database.h"

//tables in notification db
NSString * const TABLES[] = {@"delivered", @"displayed", @"record", @"requests", @"snoozed"};

@implementation Database

@synthesize database;

+(NSString*)displayNameForMessenger:(MessengerTarget)messenger
{
    NSString* displayName = @"Signal";
    
    switch(messenger)
    {
        case MessengerTargetTelegram:
            displayName = @"Telegram";
            break;
            
        case MessengerTargetSignal:
        default:
            break;
    }
    
    return displayName;
}

+(NSArray<NSString*>*)bundleIdentifiersForMessenger:(MessengerTarget)messenger
{
    NSArray<NSString*>* identifiers = nil;
    
    switch(messenger)
    {
        case MessengerTargetTelegram:
            identifiers = @[@"ru.keepcoder.Telegram", @"org.telegram.desktop"];
            break;
            
        case MessengerTargetSignal:
        default:
            identifiers = @[@"org.whispersystems.signal-desktop"];
            break;
    }
    
    return identifiers;
}

//check recursively if plist contains an identifier string
-(BOOL)object:(id)object containsIdentifier:(NSString*)identifier
{
    //string?
    if(YES == [object isKindOfClass:[NSString class]])
    {
        return [(NSString*)object isEqualToString:identifier];
    }
    
    //dictionary
    if(YES == [object isKindOfClass:[NSDictionary class]])
    {
        for(id value in [(NSDictionary*)object allValues])
        {
            if(YES == [self object:value containsIdentifier:identifier])
            {
                return YES;
            }
        }
    }
    //array
    else if(YES == [object isKindOfClass:[NSArray class]])
    {
        for(id value in (NSArray*)object)
        {
            if(YES == [self object:value containsIdentifier:identifier])
            {
                return YES;
            }
        }
    }
    
    return NO;
}

//check if parsed plist matches selected messenger
-(BOOL)message:(NSDictionary*)message matchesMessenger:(MessengerTarget)messenger
{
    //identifiers
    NSArray<NSString*>* identifiers = nil;
    
    //get supported identifiers
    identifiers = [Database bundleIdentifiersForMessenger:messenger];
    
    //scan for exact identifier matches anywhere in the plist
    for(NSString* identifier in identifiers)
    {
        if(YES == [self object:message containsIdentifier:identifier])
        {
            return YES;
        }
    }
    
    return NO;
}

//parse a record and check if it belongs to the selected messenger
-(BOOL)recordData:(NSData*)recordData matchesMessenger:(MessengerTarget)messenger parsedMessage:(NSMutableDictionary**)parsedMessage
{
    //parsed message
    NSMutableDictionary* message = nil;
    
    //plist
    id plist = nil;
    
    //identifiers
    NSArray<NSString*>* identifiers = nil;
    
    //default output
    if(nil != parsedMessage)
    {
        *parsedMessage = nil;
    }
    
    //parse plist
    @try
    {
        plist = [NSPropertyListSerialization propertyListWithData:recordData options:NSPropertyListMutableContainers format:nil error:nil];
    }
    @catch(NSException *exception)
    {
        plist = nil;
    }
    
    //save parsed dictionary
    if(YES == [plist isKindOfClass:[NSMutableDictionary class]])
    {
        message = (NSMutableDictionary*)plist;
    }
    else if(YES == [plist isKindOfClass:[NSDictionary class]])
    {
        message = [(NSDictionary*)plist mutableCopy];
    }
    
    //parsed and matched
    if(nil != message && YES == [self message:message matchesMessenger:messenger])
    {
        if(nil != parsedMessage)
        {
            *parsedMessage = message;
        }
        
        return YES;
    }
    
    //fall back to raw blob search for identifier strings
    identifiers = [Database bundleIdentifiersForMessenger:messenger];
    for(NSString* identifier in identifiers)
    {
        NSData* identifierData = [identifier dataUsingEncoding:NSUTF8StringEncoding];
        if(NSNotFound != [recordData rangeOfData:identifierData options:0 range:NSMakeRange(0, recordData.length)].location)
        {
            if(nil != parsedMessage)
            {
                *parsedMessage = message;
            }
            
            return YES;
        }
    }
    
    return NO;
}

//open db
-(BOOL)open
{
    //flag
    BOOL opened = NO;
    
    //path
    NSString* path = nil;

    //macOS 26+: db moved to group container (requires FDA)
    path = [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Group Containers/group.com.apple.usernoted/db2/db"];

    //fall back to legacy path (pre-macOS 26)
    if(YES != [[NSFileManager defaultManager] fileExistsAtPath:path])
    {
        path = [NSString stringWithFormat:@"%@/0/com.apple.notificationcenter/db2/db", [NSTemporaryDirectory() stringByDeletingLastPathComponent]];
    }
    
    //dbg msg
    NSLog(@"opening %@", path);
    
    //sanity check
    if(YES != [[NSFileManager defaultManager] fileExistsAtPath:path])
    {
        //err msg
        NSLog(@"ERROR: 'notification' database is missing...");
        
        //bail
        goto bail;
    }
    
    //open db
    if(sqlite3_open(path.UTF8String, &database) != SQLITE_OK)
    {
        //bail
        goto bail;
    }
    
    //happy
    opened = YES;
    
bail:
    
    return opened;
}

//close db
-(void)close
{
    //close db
    if(nil != self.database)
    {
        //close
        sqlite3_close(self.database);
        
        //unset
        self.database = nil;
    }
    
    return;
}

//build SQL IN clause from numeric ids
-(NSString*)clauseForNumericIDs:(NSArray<NSNumber*>*)numericIDs
{
    //clause
    NSString* clause = nil;
    
    //formatted ids
    NSMutableArray<NSString*>* formattedIDs = nil;
    
    //anything to format?
    if(0 == numericIDs.count)
    {
        //bail
        goto bail;
    }
    
    //format ids for SQL
    formattedIDs = [NSMutableArray array];
    for(NSNumber* numericID in numericIDs)
    {
        [formattedIDs addObject:numericID.stringValue];
    }
    
    //build clause
    clause = [NSString stringWithFormat:@"(%@)", [formattedIDs componentsJoinedByString:@", "]];
    
bail:
    
    return clause;
}

//get all msgs
-(NSMutableArray*)getMessages:(BOOL)all messenger:(MessengerTarget)messenger
{
    //msg
    NSMutableArray* messages = nil;
    
    //sql statement
    sqlite3_stmt* statement = NULL;
    
    //plist
    NSMutableDictionary* plist = nil;
    
    //record data
    NSData* recordData = nil;
    
    //prep statement
    if(SQLITE_OK != sqlite3_prepare_v2(database, "SELECT data FROM record", -1, &statement, nil))
    {
        //bail
        goto bail;
    }

    //alloc messages
    messages = [NSMutableArray array];
    
    //iterate over all
    // just grab/covert binary data
    while(SQLITE_ROW == sqlite3_step(statement))
    {
        //grab
        recordData = [NSData dataWithBytes:sqlite3_column_blob(statement, 0) length:sqlite3_column_bytes(statement, 0)];
        
        //all notifications?
        if(YES == all)
        {
            //try
            @try
            {
                //parse
                plist = [NSPropertyListSerialization propertyListWithData:recordData options:NSPropertyListMutableContainers format:nil error:nil];
            }
            //catch
            @catch(NSException *exception)
            {
                //skip
                continue;
            }
            
            //skip error
            if(nil == plist)
            {
                continue;
            }
        }
        //selected messenger only
        else
        {
            //match and parse
            if(YES != [self recordData:recordData matchesMessenger:messenger parsedMessage:&plist])
            {
                continue;
            }
            
            //if plist failed to parse, we still cannot display it
            if(nil == plist)
            {
                continue;
            }
        }
        
        //save
        [messages addObject:plist];
    }
    
bail:
    
    //finalize statement
    if(NULL != statement)
    {
        //finalize
        sqlite3_finalize(statement);
        
        //unset
        statement = NULL;
    }
    
    return messages;
}

//remove notifcations (msgs)
-(NSUInteger)removeMessages:(BOOL)all messenger:(MessengerTarget)messenger
{
    //rows removed
    NSUInteger removedMessages = 0;
    
    //record id clause
    NSString* recordIDClause = nil;
    
    //app id clause
    NSString* appIDClause = nil;
    
    //statement
    sqlite3_stmt* statement = NULL;
    
    //record ids
    NSMutableArray<NSNumber*>* recordIDs = nil;
    
    //app ids
    NSMutableSet<NSNumber*>* appIDs = nil;
    
    //blob
    NSData* recordData = nil;
    
    //remove all notifications?
    if(YES == all)
    {
        //dbg msg
        NSLog(@"removing all notifications");
        
        //delete for each table
        for(NSUInteger i=0; i < sizeof(TABLES)/sizeof(TABLES[0]); i++)
        {
            //delete
            if(SQLITE_OK != sqlite3_exec(database, [[NSString stringWithFormat:@"DELETE FROM %@", TABLES[i]] UTF8String], NULL, NULL, NULL))
            {
                //err msg
                NSLog(@"ERROR: failed to remove rows from %@", TABLES[i]);
                
                //skip
                continue;
            }
            
            //save for 'record'
            if(YES == [TABLES[i] isEqualToString:@"record"])
            {
                //get results
                removedMessages = sqlite3_changes(database);
            }
            
            //dbg msg
            NSLog(@"removed all rows table '%@'", TABLES[i]);
        }
    }
    //remove just selected messenger notifications?
    else
    {
        //alloc
        recordIDs = [NSMutableArray array];
        appIDs = [NSMutableSet set];
        
        //prep statement
        if(SQLITE_OK != sqlite3_prepare_v2(database, "SELECT rec_id, app_id, data FROM record", -1, &statement, nil))
        {
            //bail
            goto bail;
        }
        
        //find matching records
        while(SQLITE_ROW == sqlite3_step(statement))
        {
            //grab
            recordData = [NSData dataWithBytes:sqlite3_column_blob(statement, 2) length:sqlite3_column_bytes(statement, 2)];
            
            //match?
            if(YES != [self recordData:recordData matchesMessenger:messenger parsedMessage:nil])
            {
                continue;
            }
            
            //save ids
            [recordIDs addObject:@(sqlite3_column_int(statement, 0))];
            [appIDs addObject:@(sqlite3_column_int(statement, 1))];
        }
        
        //done with select
        sqlite3_finalize(statement);
        statement = NULL;
        
        //anything to remove?
        if(0 == recordIDs.count)
        {
            goto bail;
        }
        
        //build clauses
        recordIDClause = [self clauseForNumericIDs:recordIDs];
        appIDClause = [self clauseForNumericIDs:appIDs.allObjects];
        
        //dbg msg
        NSLog(@"removing %lu %@ notifications", (unsigned long)recordIDs.count, [Database displayNameForMessenger:messenger]);
        
        //remove matching records
        if(SQLITE_OK != sqlite3_exec(database, [[NSString stringWithFormat:@"DELETE FROM record WHERE rec_id IN %@", recordIDClause] UTF8String], NULL, NULL, NULL))
        {
            NSLog(@"ERROR: failed to remove rows from record");
            goto bail;
        }
        
        //save removed count
        removedMessages = sqlite3_changes(database);
        
        //remove matching app lists when app ids are known
        if(nil != appIDClause)
        {
            for(NSUInteger i=0; i < sizeof(TABLES)/sizeof(TABLES[0]); i++)
            {
                //skip record, already handled via rec_id
                if(YES == [TABLES[i] isEqualToString:@"record"])
                {
                    continue;
                }
                
                //delete
                if(SQLITE_OK != sqlite3_exec(database, [[NSString stringWithFormat:@"DELETE FROM %@ WHERE app_id IN %@", TABLES[i], appIDClause] UTF8String], NULL, NULL, NULL))
                {
                    //err msg
                    NSLog(@"ERROR: failed to remove rows from %@", TABLES[i]);
                    
                    //skip
                    continue;
                }
                
                //dbg msg
                NSLog(@"removed matching rows table '%@'", TABLES[i]);
            }
        }
    }
    
bail:
    
    //finalize statement
    if(NULL != statement)
    {
        //finalize
        sqlite3_finalize(statement);
        
        //unset
        statement = NULL;
    }
    
    return removedMessages;
}

//dump all notification records
-(NSMutableArray*)dumpRecords
{
    //records
    NSMutableArray* records = nil;
    
    //plist
    NSDictionary* plist = nil;
    
    //alloc
    records = [NSMutableArray array];
    
    //sql statement
    sqlite3_stmt * statement = NULL;
    
    //prep statment
    if(SQLITE_OK != sqlite3_prepare_v2(database, "SELECT data FROM record", -1, &statement, nil))
    {
        //bail
        goto bail;
    }
    
    //execute/step
    while(sqlite3_step(statement) == SQLITE_ROW)
    {
        //convert
        plist =  [NSPropertyListSerialization propertyListWithData:[NSData dataWithBytes:sqlite3_column_blob(statement, 0) length:sqlite3_column_bytes(statement, 0)] options:NSPropertyListMutableContainers format:nil error:nil];
        
        //skip errors
        if(nil == plist)
        {
            continue;
        }
        
        //save
        [records addObject:plist];
    }
    
bail:
    
    //finalize statement
    if(NULL != statement)
    {
        //finalize
        sqlite3_finalize(statement);
        
        //unset
        statement = NULL;
    }
    
    return records;
}

@end
