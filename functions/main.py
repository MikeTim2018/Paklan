# Welcome to Cloud Functions for Firebase for Python!
# To get started, simply uncomment the below code or create your own.
# Deploy with `firebase deploy`

from firebase_functions import firestore_fn, scheduler_fn, https_fn
from firebase_functions.params import SecretParam, StringParam
from firebase_admin import initialize_app, firestore, messaging, auth as admin_auth
from firebase_functions.options import SupportedRegion
import json
import os
import uuid
import datetime
import stripe
from google.api_core.exceptions import AlreadyExists
app = initialize_app()

STRIPE_SECRET_KEY = SecretParam("STRIPE_SECRET_KEY")
SUPER_ADMIN_UID = StringParam("SUPER_ADMIN_UID")
STRIPE_WEBHOOK_SECRET = SecretParam("STRIPE_WEBHOOK_SECRET")
STRIPE_CONNECT_WEBHOOK_SECRET = SecretParam("STRIPE_CONNECT_WEBHOOK_SECRET")

REGION = SupportedRegion.US_CENTRAL1
PLATFORM_FEE_PERCENTAGE = 0.09

@https_fn.on_call(max_instances=40, memory=256) #min_instances=1 $2.5 dollars month to fasten load times
def get_time_from_server(req: https_fn.CallableRequest):
    """
    Gets the datetime from firebase directly
    """
    return {"server_datetime": str(datetime.datetime.now(datetime.timezone.utc)).replace(" ", "T")}

@scheduler_fn.on_schedule(schedule="0 */6 * * *")
def send_reminder(_) -> None:
    """
    updates the remaining time on the firestore database for all in progress transactions
    runs every 10 minutes, so that if a deal expired, cancels it and x number of
      times in a day user will get notified that the deal is abou to expire
    Args:
        event (scheduler_fn.ScheduledEvent): _description_
    """
    db = firestore.client()
    transactions = db.collection("transactions").where("status", "in", ["Aceptado", "Enviado"])
    transactions_list = transactions.get()
    for transac in transactions_list:
        transaction_dict = transac.to_dict()
        time_rem = transaction_dict.get('timeLimit') - datetime.datetime.now(datetime.timezone.utc)
        minutes, _ = divmod(time_rem.days * 1400*60 + time_rem.seconds, 60)
        if minutes <= 0:
            continue
        if time_rem.days > 2:
            continue
        status = db.collection("transactions").document(transaction_dict.get("transactionId")).collection("status").document(
                                                                                        transaction_dict.get("statusId")
                                                                                        ).get()
        status_dict = status.to_dict()
        buyer_doc = db.collection("users").document(transaction_dict.get("members")["buyerId"])
        buyer = buyer_doc.get().to_dict()
        seller_doc = db.collection("users").document(transaction_dict.get("members")["sellerId"])
        seller = seller_doc.get().to_dict()
        time_result = f"{time_rem.days} días" if time_rem.days>0 else f"{minutes//60} horas"
        if buyer.get("tokens"):
            msg = messaging.send_each_for_multicast(
                multicast_message=messaging.MulticastMessage(
                    notification=messaging.Notification(
                        title=f"Te quedan {time_result} para {"Aceptar" if not status_dict.get("buyerConfirmation") else "Concretar"} un Trato con {seller.get("displayName")}",
                        body=f"Estatus: {transaction_dict.get("status")}, Monto: ${transaction_dict.get("amount")} mxn.\n{status_dict.get("details")}"
                    ),
                    tokens=buyer.get("tokens"),
                    data={
                        "message": f"Tienes una nueva actualización de un Trato con {seller.get("displayName")}",
                        "status": transaction_dict.get("status"),
                        "transaction": json.dumps({
                            "transactionId": transaction_dict.get("transactionId"),
                            "statusId": transaction_dict.get("statusId"),
                            "details": status_dict.get("details"),
                        })
                    },
                    android=messaging.AndroidConfig(priority='high')
                )
            )
            print(msg.failure_count)
            tokens_to_erase = []
            if msg.failure_count>0:
                for index, response in enumerate(msg.responses):
                    if response.success:
                        continue
                    print(response.exception)
                    print(response.exception.code)
                    if response.exception.code == 'NOT_FOUND':
                        tokens_to_erase.append(index)
            new_tokens = [token for ind, token in enumerate(buyer.get("tokens")) if ind not in tokens_to_erase]
            buyer_doc.update({
                "tokens": new_tokens
            })
        if not seller.get("tokens"):
            return
        msg2 = messaging.send_each_for_multicast(
            multicast_message=messaging.MulticastMessage(
                tokens=seller.get("tokens"),
                notification=messaging.Notification(
                    title=f"Te quedan {time_result} para {"Aceptar" if not status_dict.get("sellerConfirmation") else "Concretar"} un Trato con {buyer.get("displayName")}",
                    body=f"Estatus: {status_dict.get("status")}, Monto: ${transaction_dict.get("amount")} mxn.\n{status_dict.get("details")}"
                ),
                data={
                    "message": f"Tienes una nueva actualización de un Trato con {buyer.get("displayName")}",
                    "status": status_dict.get("status"),
                    "transaction": json.dumps({
                        "transactionId": transaction_dict.get("transactionId"),
                        "statusId": transaction_dict.get("statusId"),
                        "details": status_dict.get("details"),
                    })
                },
                android=messaging.AndroidConfig(priority='high')
            )
        )
        tokens_to_erase = []
        print(msg2.failure_count)
        if msg2.failure_count>0:
            for index, response in enumerate(msg2.responses):
                if response.success:
                    continue
                if response.exception.code == 'NOT_FOUND':
                    tokens_to_erase.append(index)
        new_tokens = [token for ind, token in enumerate(seller.get("tokens")) if ind not in tokens_to_erase]
        seller_doc.update({
            "tokens": new_tokens
        })

@scheduler_fn.on_schedule(schedule="0 7 */2 * *")
def send_reminder_days(_) -> None:
    """
    updates the remaining time on the firestore database for all in progress transactions
    runs every 10 minutes, so that if a deal expired, cancels it and x number of
      times in a day user will get notified that the deal is abou to expire
    Args:
        event (scheduler_fn.ScheduledEvent): _description_
    """
    db = firestore.client()
    transactions = db.collection("transactions").where("status", "in", ["Aceptado", "Enviado"])
    transactions_list = transactions.get()
    for transac in transactions_list:
        transaction_dict = transac.to_dict()
        time_rem = transaction_dict.get('timeLimit') - datetime.datetime.now(datetime.timezone.utc)
        minutes, _ = divmod(time_rem.days * 1400*60 + time_rem.seconds, 60)
        if minutes <= 0:
            continue
        if time_rem.days <= 2:
            continue
        status = db.collection("transactions").document(transaction_dict.get("transactionId")).collection("status").document(
                                                                                        transaction_dict.get("statusId")
                                                                                        ).get()
        status_dict = status.to_dict()
        buyer_doc = db.collection("users").document(transaction_dict.get("members")["buyerId"])
        buyer = buyer_doc.get().to_dict()
        seller_doc = db.collection("users").document(transaction_dict.get("members")["sellerId"])
        seller = seller_doc.get().to_dict()
        time_result = f"{time_rem.days} días" if time_rem.days>0 else f"{minutes//60} horas"
        if buyer.get("tokens"):
            msg = messaging.send_each_for_multicast(
                multicast_message=messaging.MulticastMessage(
                    notification=messaging.Notification(
                        title=f"Te quedan {time_result} para {"Aceptar" if not status_dict.get("buyerConfirmation") else "Concretar"} un Trato con {seller.get("displayName")}",
                        body=f"Estatus: {transaction_dict.get("status")}, Monto: ${transaction_dict.get("amount")} mxn.\n{status_dict.get("details")}"
                    ),
                    tokens=buyer.get("tokens"),
                    data={
                        "message": f"Tienes una nueva actualización de un Trato con {seller.get("displayName")}",
                        "status": transaction_dict.get("status"),
                        "transaction": json.dumps({
                            "transactionId": transaction_dict.get("transactionId"),
                            "statusId": transaction_dict.get("statusId"),
                            "details": status_dict.get("details"),
                        })
                    },
                    android=messaging.AndroidConfig(priority='high')
                )
            )
            print(msg.failure_count)
            tokens_to_erase = []
            if msg.failure_count>0:
                for index, response in enumerate(msg.responses):
                    if response.success:
                        continue
                    print(response.exception)
                    print(response.exception.code)
                    if response.exception.code == 'NOT_FOUND':
                        tokens_to_erase.append(index)
            new_tokens = [token for ind, token in enumerate(buyer.get("tokens")) if ind not in tokens_to_erase]
            buyer_doc.update({
                "tokens": new_tokens
            })
        if not seller.get("tokens"):
            return
        msg2 = messaging.send_each_for_multicast(
            multicast_message=messaging.MulticastMessage(
                tokens=seller.get("tokens"),
                notification=messaging.Notification(
                    title=f"Te quedan {time_result} para {"Aceptar" if not status_dict.get("sellerConfirmation") else "Concretar"} un Trato con {buyer.get("displayName")}",
                    body=f"Estatus: {status_dict.get("status")}, Monto: ${transaction_dict.get("amount")} mxn.\n{status_dict.get("details")}"
                ),
                data={
                    "message": f"Tienes una nueva actualización de un Trato con {buyer.get("displayName")}",
                    "status": status_dict.get("status"),
                    "transaction": json.dumps({
                        "transactionId": transaction_dict.get("transactionId"),
                        "statusId": transaction_dict.get("statusId"),
                        "details": status_dict.get("details"),
                    })
                },
                android=messaging.AndroidConfig(priority='high')
            )
        )
        tokens_to_erase = []
        print(msg2.failure_count)
        if msg2.failure_count>0:
            for index, response in enumerate(msg2.responses):
                if response.success:
                    continue
                if response.exception.code == 'NOT_FOUND':
                    tokens_to_erase.append(index)
        new_tokens = [token for ind, token in enumerate(seller.get("tokens")) if ind not in tokens_to_erase]
        seller_doc.update({
            "tokens": new_tokens
        })

@scheduler_fn.on_schedule(schedule="1 */1 * * *")
def update_remaining_hours(_) -> None:
    """
    updates the remaining time on the firestore database for all in progress transactions
    runs every 10 minutes, so that if a deal expired, cancels it and x number of
      times in a day user will get notified that the deal is abou to expire
    Args:
        event (scheduler_fn.ScheduledEvent): _description_
    """
    db = firestore.client()
    transactions = db.collection("transactions").where("status", "in", ["Aceptado", "Enviado"])
    transactions_list = transactions.get()
    for transac in transactions_list:
        transaction_dict = transac.to_dict()
        time_rem = transaction_dict.get('timeLimit') - datetime.datetime.now(datetime.timezone.utc)
        minutes, _ = divmod(time_rem.days * 86400 + time_rem.seconds, 60)
        if minutes <= 59:
            status = db.collection("transactions").document(transaction_dict.get("transactionId")).collection("status").document(
                                                                                        transaction_dict.get("statusId")
                                                                                        ).get()
            status_dict = status.to_dict()
            if status_dict.get("paymentTransferred"):
                continue  # paid deals are never cancelled by the timeout
            cancelled_date = datetime.datetime.now(datetime.timezone.utc)
            _, new_status = db.collection("transactions").document(transaction_dict.get("transactionId")).collection("status").add(
                {
                 "transactionId": transaction_dict.get("transactionId"),
                 "buyerConfirmation": status_dict.get("buyerConfirmation"),
                 "sellerConfirmation": status_dict.get("sellerConfirmation"),
                 "details": "Trato Cancelado Por Paklan. ¡Se agotó el tiempo!",
                 "status": "Cancelado",
                 "sellerId": status_dict.get("sellerId"),
                 "buyerId": status_dict.get("buyerId"),
                 "cancelled": True,
                 "reimbursementDone": status_dict.get("reimbursementDone"),
                 "paymentDone": status_dict.get("paymentDone"),
                 "paymentTransferred": status_dict.get("paymentTransferred"),
                 "creationDate": cancelled_date
               }
            )
            db.collection("transactions").document(transaction_dict.get("transactionId")).update(
                {
                    "updatedDate": cancelled_date,
                    "status": "Cancelado",
                    "statusId": new_status.id,
                }
            )
            new_status.update(
                {
                    "statusId": new_status.id
                }
            )

@firestore_fn.on_document_created(
    max_instances=40,
    document="chats/{chatId}/messages/{messageId}",
    region=SupportedRegion.US_CENTRAL1
)
def send_message_notifications(event: firestore_fn.Event[firestore_fn.DocumentSnapshot | None]) -> None:
    """
    Function to send notifications when a new message is created.
    Idempotent: if triggered twice for the same message, only processes once.
    """
    if event.data is None:
        print("no event data is provided!")
        return

    try:
        print("retrieving data from event")
        chat_id = event.params['chatId']
        message_id = event.params['messageId']
        sender_id = event.data.get("senderId")
        sender_name = event.data.get("senderName")
        message_text = event.data.get('message')
    except KeyError as ky:
        print(f"an error in event data occurred {ky}")
        return

    db = firestore.client()

    # --- 1. IDEMPOTENCY & TRANSACTION LOCKING HANDLING ---
    chat_ref = db.collection("chats").document(chat_id)

    @firestore.transactional
    def update_in_transaction(transaction_db, chat_document):
        """
        Atomically check if message was processed and update notification counts.
        Returns: (chat_data, user_token_map) or (None, {}) if already processed
        """
        # Get chat data (transaction as keyword argument)
        chat_snapshot = chat_document.get(transaction=transaction_db)
        if not chat_snapshot.exists:
            print(f"Chat {chat_id} does not exist")
            return None, {}, [], []

        chat_data = chat_snapshot.to_dict()

        # Verify if this message was already processed (Idempotency check)
        processed_messages = chat_data.get("processedMessages", {})
        if processed_messages.get(message_id):
            print(f"Message {message_id} already processed. Skipping notification.")
            return None, {}, []

        # Get chat members (excluding sender)
        chat_members = chat_data.get("members", [])
        chat_members_filtered = [member for member in chat_members if member != sender_id]

        # Update notification count for each recipient and collect tokens
        # Map tokens to user IDs for cleanup later
        user_token_map = {}  # {user_id: [tokens]}
        recipients = []

        for member_id in chat_members_filtered:
            user_ref = db.collection("users").document(member_id)
            user_snapshot = user_ref.get(transaction=transaction_db)

            if user_snapshot.exists:
                user_dict = user_snapshot.to_dict()

                # The notificationNumber counter is updated by the
                # notifications/{id} trigger when the notification doc is created
                recipients.append(member_id)

                # Collect FCM tokens and map to user ID
                tokens = user_dict.get('tokens', [])
                if tokens:
                    user_token_map[member_id] = tokens

        # Mark this message as processed to guarantee idempotency
        transaction_db.update(chat_document, {
            f"processedMessages.{message_id}": True
        })

        return chat_data, user_token_map, recipients

    # Execute our database operation safely in a transaction
    chat_data, user_token_map, recipients = update_in_transaction(db.transaction(), chat_ref)

    # If this execution is a duplicate, stop right here before sending double notifications
    if chat_data is None:
        return

    # --- 1b. CREATE NOTIFICATION DOCS (deep link to where the chat originated) ---
    target_type, target_id = _resolve_chat_origin(chat_data)
    preview = (message_text or "")[:140]
    for member_id in recipients:
        try:
            _create_notification(
                user_id=member_id,
                notif_type="new_message",
                title=f"Nuevo mensaje de {sender_name}",
                body=preview,
                target_type=target_type,
                target_id=target_id,
                extra={"chatId": chat_id, "messageId": message_id},
            )
        except Exception as e:
            print(f"Error creating notification for {member_id}: {e}")

    # --- 2. SEND NOTIFICATIONS (Outside transaction) ---
    if not user_token_map:
        print("No tokens found for recipients")
        return

    # Flatten tokens and create a mapping for cleanup
    # token_to_user_map: {token: user_id}
    all_tokens = []
    token_to_user_map = {}
    for user_id, tokens in user_token_map.items():
        for token in tokens:
            all_tokens.append(token)
            token_to_user_map[token] = user_id

    print(f"All tokens are ready: {len(all_tokens)} tokens from {len(user_token_map)} users")
    print("sending multicast message...")

    title = f"Nuevo mensaje de {sender_name} en el chat"
    body = f"{message_text}"

    try:
        msg = messaging.send_each_for_multicast(
            multicast_message=messaging.MulticastMessage(
                notification=messaging.Notification(
                    title=title,
                    body=body
                ),
                tokens=all_tokens,
                data={
                    "title": title,
                    "message": message_text,
                    "chatId": chat_id
                },
                android=messaging.AndroidConfig(priority='high')
            )
        )

        print(f"Notification sent successfully. Success: {msg.success_count}, Failure: {msg.failure_count}")

        # --- 3. CLEAN UP INVALID TOKENS ---
        if msg.failure_count > 0:
            print(f"Processing {msg.failure_count} failed notifications...")

            # Track which tokens to remove for each user
            # user_invalid_tokens: {user_id: [invalid_tokens]}
            user_invalid_tokens:dict = {}

            for index, response in enumerate(msg.responses):
                if response.success:
                    continue

                # Get the token that failed
                failed_token = all_tokens[index]

                # Check if it's a NOT_FOUND error (invalid/expired token)
                if response.exception and response.exception.code == 'NOT_FOUND':
                    print(f"Token no longer valid: {failed_token[:20]}...")

                    # Find which user this token belongs to
                    user_id = token_to_user_map.get(failed_token)
                    if user_id:
                        if user_id not in user_invalid_tokens:
                            user_invalid_tokens[user_id] = []
                        user_invalid_tokens[user_id].append(failed_token)
                else:
                    # Log other types of errors
                    print(f"Notification error for token {failed_token[:20]}...: {response.exception}")

            # Remove invalid tokens from each user
            if user_invalid_tokens:
                print(f"Removing invalid tokens from {len(user_invalid_tokens)} users...")

                for user_id, invalid_tokens in user_invalid_tokens.items():
                    try:
                        user_ref = db.collection("users").document(user_id)

                        # Get current tokens
                        current_tokens = user_token_map.get(user_id, [])

                        # Filter out invalid tokens
                        new_tokens = [token for token in current_tokens if token not in invalid_tokens]

                        # Update user document
                        user_ref.update({
                            "tokens": new_tokens
                        })

                        print(f"User {user_id}: Removed {len(invalid_tokens)} invalid tokens. {len(new_tokens)} tokens remaining.")
                    except Exception as e:
                        print(f"Error updating tokens for user {user_id}: {e}")

    except Exception as e:
        print(f"Error sending notifications: {e}")



def _log_transaction_notification(user_id, title, body, transaction_id, status, status_id) -> None:
    try:
        _create_notification(
            user_id=user_id,
            notif_type="transaction_update",
            title=title,
            body=body,
            target_type="transaction",
            target_id=transaction_id,
            extra={"status": status, "statusId": status_id},
        )
    except Exception as e:
        print(f"Error logging notification for {user_id}: {e}")


@firestore_fn.on_document_created(max_instances=40, document="transactions/{transactionId}/status/{statusId}", region=SupportedRegion.US_CENTRAL1) #min_instances=5 costs $35.25 dollars monthly to keep warm in production only to fasten responses on deals
def update_transactions(event: firestore_fn.Event[firestore_fn.DocumentSnapshot | None]) -> None:
    """
    Function to update the transaction status and status date when status is created
    """
    if event.data is None:
        print("no event data is provided!")
        return
    try:
        print("retrieving data from event")
        data = event.data.to_dict()
        status = data.get("status")
        transaction_id = event.params['transactionId']
        status_id = event.params['statusId']
        buyer_confirmation = data.get("buyerConfirmation")
        seller_confirmation = data.get("sellerConfirmation")
        
        # Safely extract optional ratings
        buyer_rating = data.get("buyerRating")
        seller_rating = data.get("sellerRating")
        seller_rating_message = data.get("completedRatingMessageForSeller", [])
        buyer_rating_message = data.get("completedRatingMessageForBuyer", [])
        previous_state_id = data.get("previousStateId")
    except KeyError as ky:
        print(f"an error in event data occurred {ky}")
        return

    print("finished validating the event data")
    db = firestore.client()
    # --- 1. IDEMPOTENCY & TRANSACTION LOCKING HANDLING ---
    transaction_document = db.collection("transactions").document(transaction_id)
    
    # Using an atomic transaction block to handle state updates and mathematical increments safely
    @firestore.transactional
    def update_in_transaction(transaction_db, tx_ref, status_ref):
        tx_snapshot = tx_ref.get(transaction=transaction_db)
        tx_data = tx_snapshot.to_dict() if tx_snapshot.exists else {}
        
        # Verify if this specific status update was already calculated (Idempotency check)
        processed_ratings = tx_data.get("processedRatings", {})
        if processed_ratings.get(status_id):
            print(f"Status {status_id} already processed. Skipping aggregation.")
            return tx_data, False
            
        # Update root transaction metrics using native Firestore timestamps
        server_timestamp = firestore.SERVER_TIMESTAMP
        updates = {"updatedDate": server_timestamp}
        
        if not tx_data.get('creationDate'):
            updates["creationDate"] = server_timestamp
            updates["timeLimit"] = datetime.datetime.now(datetime.timezone.utc) + datetime.timedelta(days=1)
            
        if status == "Aceptado" and 'Trato aceptado' in tx_data.get("details", ""):
            updates["creationDate"] = server_timestamp
            updates["timeLimit"] = datetime.datetime.now(datetime.timezone.utc) + datetime.timedelta(days=10)
            
        transaction_db.update(tx_ref, updates)
        
        # Update the nested status doc timestamps
        transaction_db.update(status_ref, {
            "creationDate": server_timestamp,
            "updatedDate": server_timestamp
        })
        
        # --- 2. MULTI-ROLE SCORE AGGREGATION ---
        members = tx_data.get("members", {})
        
        # Aggregate Seller Stats
        if seller_rating is not None and "sellerId" in members:
            seller_id = members["sellerId"]
            seller_ref = db.collection("sellers").document(seller_id)
            seller_snap = seller_ref.get(transaction_db)
            
            s_data = seller_snap.to_dict() if seller_snap.exists else {}
            current_sum = s_data.get("totalRatingSum", 0)
            current_count = s_data.get("ratingCount", 0)
            
            new_sum = current_sum + int(seller_rating)
            new_count = current_count + 1
            new_average = round(new_sum / new_count, 2)
            
            # Using set with merge=True lets this work seamlessly if the collection/doc is missing
            transaction_db.set(seller_ref, {
                "totalRatingSum": firestore.Increment(int(seller_rating)),
                "ratingCount": firestore.Increment(1),
                "averageRating": new_average,
                "lastRatingMessage": ', '.join(seller_rating_message),
                "updatedDate": server_timestamp,
                "transactionId": transaction_id
            }, merge=True)
            
        # Aggregate Buyer Stats
        if buyer_rating is not None and "buyerId" in members:
            buyer_id = members["buyerId"]
            buyer_ref = db.collection("buyers").document(buyer_id)
            buyer_snap = buyer_ref.get(transaction_db)
            
            b_data = buyer_snap.to_dict() if buyer_snap.exists else {}
            current_sum = b_data.get("totalRatingSum", 0)
            current_count = b_data.get("ratingCount", 0)
            
            new_sum = current_sum + int(buyer_rating)
            new_count = current_count + 1
            new_average = round(new_sum / new_count, 2)
            
            transaction_db.set(buyer_ref, {
                "totalRatingSum": firestore.Increment(int(buyer_rating)),
                "ratingCount": firestore.Increment(1),
                "averageRating": new_average,
                "lastRatingMessage": ', '.join(buyer_rating_message),
                "updatedDate": server_timestamp,
                "transactionId": transaction_id
            }, merge=True)
            
        # Flag this status_id as processed inside the transaction parent to guarantee idempotency
        transaction_db.update(tx_ref, {
            f"processedRatings.{status_id}": True
        })
        
        return tx_data, True

    # Execute our database operation safely
    status_document = transaction_document.collection("status").document(status_id)
    transaction, is_new_execution = update_in_transaction(db.transaction(), transaction_document, status_document)
    
    # If this execution is a duplicate, stop right here before sending double notifications
    if not is_new_execution:
        return
    if status == "Completado" and (buyer_rating is not None or seller_rating is not None):
        return
    print("validating previous state id")
    previous_state = {}
    if previous_state_id and status == 'Aceptado':
        print("previous id found!")
        previous_state = db.collection("transactions").document(transaction_id).collection("status").document(previous_state_id).get().to_dict()
    buyer_doc = db.collection("users").document(transaction.get("members")["buyerId"])
    buyer = buyer_doc.get().to_dict()
    seller_doc = db.collection("users").document(transaction.get("members")["sellerId"])
    seller = seller_doc.get().to_dict()
    print(f"building the response for each step of the process {status}")
    title_buyer = ""
    title_seller = ""
    body_buyer = ""
    body_seller = ""
    if status == 'Enviado' and not buyer_confirmation:
        title_buyer = "🚨 ¡Nueva propuesta esperándote!"
        body_buyer = f"{seller.get("displayName")} quiere hacer trato contigo. Revisa los detalles y decide si aceptarla o no."
        title_seller = "✅ ¡Listo! Tu oferta fue enviada"
        body_seller = f"Tu propuesta ya está en manos de {buyer.get("displayName")}. Espera su respuesta."
    if status == "Enviado" and not seller_confirmation:
        title_buyer = "✅ ¡Listo! Tu oferta fue enviada"
        body_buyer = f"Tu propuesta ya está en manos de {seller.get("displayName")}. Espera su respuesta."
        title_seller = "🚨 ¡Nueva propuesta esperándote!"
        body_seller = f"{buyer.get("displayName")} quiere hacer trato contigo. Revisa los detalles y decide si aceptarla o no."
    if status == 'Aceptado':
        print("validating previous state...")
        print(previous_state.get("buyerConfirmation"))
        if previous_state.get("buyerConfirmation"):
            title_buyer = f"🎉 ¡{seller.get("displayName")} aceptó tu propuesta!"
            body_buyer = "Recuerda que tienen 8 días para completar su trato"
            title_seller = "✅ ¡Aceptaste la propuesta!"
            body_seller = f"Ahora tienes un trato con {buyer.get('displayName')}. Espera el siguiente paso."
            
        if previous_state.get("sellerConfirmation"):
            title_seller = f"🎉 ¡{buyer.get("displayName")} aceptó tu propuesta!"
            body_seller = "Recuerda que tienen 8 días para completar su trato"
            title_buyer = "✅ ¡Aceptaste la propuesta!"
            body_buyer = f"Ahora tienes un trato con {seller.get('displayName')}. Espera el siguiente paso."
    if status == 'Depositado':
        title_seller = f'💰 {buyer.get("displayName")} realizó el pago'
        title_buyer = '✅ Pago exitoso'
        body_buyer = f'Tu pago está resguardado por Paklan. Se liberará a {seller.get("displayName")} cuando Paklan verifique los productos.'
        body_seller = 'Para liberar el pago, envía los productos, una vez enviados a Paklan y verificados, se liberarán los recursos'
    if status == 'Completado':
        title_seller = '🤝¡Trato finalizado con éxito!'
        title_buyer = '🤝¡Trato finalizado con éxito!'
        body_buyer = f'Paklan verificó los productos y el pago fue liberado a {seller.get("displayName")}. ¡Gracias por formar parte!'
        body_seller = f'Paklan verificó los productos y el pago de {buyer.get("displayName")} fue transferido a tu cuenta. ¡Gracias por formar parte!'
    if status == 'Liberar':
        title_seller = '📦 Productos verificados'
        title_buyer = '📦 Productos verificados'
        body_buyer = f'Paklan verificó los productos de {seller.get("displayName")}. Estamos liberando el pago.'
        body_seller = 'Paklan verificó tus productos. Estamos liberando tu pago; recuerda tener tu cuenta de cobro configurada.'
    if status == 'Cancelado':
        title_seller = '🚫 El trato ha sido cancelado'
        title_buyer = '🚫 El trato ha sido cancelado'
        body_buyer = f'El trato con {seller.get("displayName")} ha sido cancelado.'
        body_seller = f'El trato con {buyer.get("displayName")} ha sido cancelado.'
    if buyer.get("tokens"):
        print("sending multicast message to buyer")
        msg = messaging.send_each_for_multicast(
            multicast_message=messaging.MulticastMessage(
                notification=messaging.Notification(
                    title=title_buyer,
                    body=body_buyer
                ),
                tokens=buyer.get("tokens"),
                data={
                    "message": title_buyer,
                    "status": status,
                    "transaction": json.dumps({
                        "transactionId": transaction.get("transactionId"),
                        "statusId": transaction.get("statusId"),
                        "details": event.data.get("details"),
                    })
                },
                android=messaging.AndroidConfig(priority='high')
            )
        )
        print(msg.failure_count)
        if msg.success_count > 0 and title_buyer and status != 'Depositado':
            _log_transaction_notification(
                transaction.get("members")["buyerId"], title_buyer, body_buyer,
                transaction_id, status, status_id)
        tokens_to_erase = []
        if msg.failure_count>0:
            for index, response in enumerate(msg.responses):
                if response.success:
                    continue
                print(response.exception)
                print(response.exception.code)
                if response.exception.code == 'NOT_FOUND':
                    tokens_to_erase.append(index)
        new_tokens = [token for ind, token in enumerate(buyer.get("tokens")) if ind not in tokens_to_erase]
        buyer_doc.update({
            "tokens": new_tokens
        })
    if not seller.get("tokens"):
        return
    print("sending multicast message to seller")
    msg2 = messaging.send_each_for_multicast(
        multicast_message=messaging.MulticastMessage(
            tokens=seller.get("tokens"),
            notification=messaging.Notification(
                title=title_seller,
                body=body_seller
            ),
            data={
                "message": title_seller,
                "status": status,
                "transaction": json.dumps({
                    "transactionId": transaction.get("transactionId"),
                    "statusId": transaction.get("statusId"),
                    "details": event.data.get("details"),
                })
            },
            android=messaging.AndroidConfig(priority='high')
        )
    )
    if msg2.success_count > 0 and title_seller and status != 'Depositado':
        _log_transaction_notification(
            transaction.get("members")["sellerId"], title_seller, body_seller,
            transaction_id, status, status_id)
    tokens_to_erase = []
    print(msg2.failure_count)
    if msg2.failure_count>0:
        for index, response in enumerate(msg2.responses):
            if response.success:
                continue
            if response.exception.code == 'NOT_FOUND':
                tokens_to_erase.append(index)
    new_tokens = [token for ind, token in enumerate(seller.get("tokens")) if ind not in tokens_to_erase]
    seller_doc.update({
        "tokens": new_tokens
    })


# ============================================================================
# HELPERS
# ============================================================================

class _LazyFirestoreClient:
    """Defers firestore.client() until first real use inside a function.

    firebase deploy statically imports this module in a local process with
    no Application Default Credentials just to read function metadata for
    functions.yaml. Calling firestore.client() at import time crashes that
    analysis step; every attribute access below is forwarded to a real
    client built lazily, the first time a deployed function actually runs.
    """

    def __init__(self):
        self._client = None

    def __getattr__(self, name):
        if self._client is None:
            self._client = firestore.client()
        return getattr(self._client, name)


db = _LazyFirestoreClient()


# ============================================================================
# HELPERS
# ============================================================================

def _require_auth(req: https_fn.CallableRequest) -> str:
    if req.auth is None:
        raise https_fn.HttpsError(
            https_fn.FunctionsErrorCode.UNAUTHENTICATED,
            "Sign in required.",
        )
    return req.auth.uid


def _calculate_fees(amount: int) -> tuple[int, int]:
    """Split a charge amount (in cents) into (platform_fee, seller_amount)."""
    platform_fee = round(amount * PLATFORM_FEE_PERCENTAGE)
    return platform_fee, amount - platform_fee


def _get_or_create_customer(uid: str, email: str | None) -> str:
    user_ref = db.collection("users").document(uid)
    user_snap = user_ref.get()
    customer_id = (user_snap.to_dict() or {}).get("stripeCustomerId") if user_snap.exists else None

    if customer_id:
        return customer_id

    customer = stripe.Customer.create(
        email=email,
        metadata={"firebaseUserId": uid},
    )
    user_ref.set({"stripeCustomerId": customer.id}, merge=True)
    return customer.id


# ============================================================================
# CONNECTED ACCOUNTS — SELLER ONBOARDING
# ============================================================================

@https_fn.on_call(
    max_instances=40,
    memory=256,
    region=REGION,
    secrets=[STRIPE_SECRET_KEY],
)
def create_connected_account(req: https_fn.CallableRequest) -> dict:
    uid = _require_auth(req)
    stripe.api_key = STRIPE_SECRET_KEY.value

    email = req.data.get("email") or req.auth.token.get("email")
    country = req.data.get("country", "MX")
    account_type = req.data.get("accountType", "express")

    user_ref = db.collection("users").document(uid)
    user_snap = user_ref.get()
    if user_snap.exists and user_snap.to_dict().get("stripeConnectedAccountId"):
        raise https_fn.HttpsError(
            https_fn.FunctionsErrorCode.ALREADY_EXISTS,
            "User already has a connected account.",
        )

    try:
        account = stripe.Account.create(
            type=account_type,
            country=country,
            email=email,
            capabilities={
                "card_payments": {"requested": True},
                "transfers": {"requested": True},
            },
            business_type="individual",
            metadata={"firebaseUserId": uid},
        )
    except stripe.error.StripeError as e:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.INTERNAL, str(e))

    db.collection("connectedAccounts").document(account.id).set({
        "userId": uid,
        "accountType": account_type,
        "chargesEnabled": account.charges_enabled,
        "payoutsEnabled": account.payouts_enabled,
        "onboardingComplete": False,
        "metadata": dict(account.metadata),
        "createdAt": firestore.SERVER_TIMESTAMP,
        "updatedAt": firestore.SERVER_TIMESTAMP,
    })

    user_ref.set({
        "stripeConnectedAccountId": account.id,
        "role": "seller",
        "updatedAt": firestore.SERVER_TIMESTAMP,
    }, merge=True)

    return {"success": True, "accountId": account.id}


@https_fn.on_call(
    max_instances=40,
    memory=256,
    region=REGION,
    secrets=[STRIPE_SECRET_KEY],
)
def create_account_link(req: https_fn.CallableRequest) -> dict:
    uid = _require_auth(req)
    stripe.api_key = STRIPE_SECRET_KEY.value

    account_id = req.data.get("accountId")
    return_url = req.data.get("returnUrl")
    refresh_url = req.data.get("refreshUrl")

    if not account_id:
        raise https_fn.HttpsError(
            https_fn.FunctionsErrorCode.INVALID_ARGUMENT, "accountId is required."
        )

    account_snap = db.collection("connectedAccounts").document(account_id).get()
    if not account_snap.exists or account_snap.to_dict().get("userId") != uid:
        raise https_fn.HttpsError(
            https_fn.FunctionsErrorCode.PERMISSION_DENIED, "Not your account."
        )

    try:
        link = stripe.AccountLink.create(
            account=account_id,
            refresh_url=refresh_url,
            return_url=return_url,
            type="account_onboarding",
        )
    except stripe.error.StripeError as e:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.INTERNAL, str(e))

    return {"success": True, "url": link.url}


@https_fn.on_call(
    max_instances=40,
    memory=256,
    region=REGION,
    secrets=[STRIPE_SECRET_KEY],
)
def get_account_status(req: https_fn.CallableRequest) -> dict:
    uid = _require_auth(req)
    stripe.api_key = STRIPE_SECRET_KEY.value

    user_snap = db.collection("users").document(uid).get()
    account_id = (user_snap.to_dict() or {}).get("stripeConnectedAccountId") if user_snap.exists else None

    if not account_id:
        return {"hasAccount": False}

    try:
        account = stripe.Account.retrieve(account_id)
    except stripe.error.StripeError as e:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.INTERNAL, str(e))

    db.collection("connectedAccounts").document(account_id).update({
        "chargesEnabled": account.charges_enabled,
        "payoutsEnabled": account.payouts_enabled,
        "onboardingComplete": account.details_submitted,
        "updatedAt": firestore.SERVER_TIMESTAMP,
    })

    if account.payouts_enabled:
        _release_pending_payouts(uid)

    return {
        "hasAccount": True,
        "accountId": account.id,
        "chargesEnabled": account.charges_enabled,
        "payoutsEnabled": account.payouts_enabled,
        "detailsSubmitted": account.details_submitted,
        "requiresAction": len(account.requirements.currently_due) > 0,
    }


# ============================================================================
# PAYMENTS
# ============================================================================

@https_fn.on_call(
    max_instances=40,
    memory=256,
    timeout_sec=30,
    region=REGION,
    secrets=[STRIPE_SECRET_KEY],
)
def create_payment_intent(req: https_fn.CallableRequest) -> dict:
    uid = _require_auth(req)
    stripe.api_key = STRIPE_SECRET_KEY.value

    amount = req.data.get("amount")
    currency = req.data.get("currency", "usd")
    seller_id = req.data.get("sellerId")
    description = req.data.get("description")
    metadata = req.data.get("metadata") or {}

    if not isinstance(amount, int) or amount <= 0:
        raise https_fn.HttpsError(
            https_fn.FunctionsErrorCode.INVALID_ARGUMENT, "amount must be a positive integer (cents)."
        )
    if not seller_id:
        raise https_fn.HttpsError(
            https_fn.FunctionsErrorCode.INVALID_ARGUMENT, "sellerId is required."
        )

    seller_snap = db.collection("users").document(seller_id).get()
    if not seller_snap.exists:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.NOT_FOUND, "Seller not found.")

    connected_account_id = seller_snap.to_dict().get("stripeConnectedAccountId")
    if not connected_account_id:
        raise https_fn.HttpsError(
            https_fn.FunctionsErrorCode.FAILED_PRECONDITION,
            "Seller has not completed onboarding.",
        )

    account_snap = db.collection("connectedAccounts").document(connected_account_id).get()
    if not account_snap.exists or not account_snap.to_dict().get("chargesEnabled"):
        raise https_fn.HttpsError(
            https_fn.FunctionsErrorCode.FAILED_PRECONDITION,
            "Seller account is not ready to accept payments.",
        )

    platform_fee, seller_amount = _calculate_fees(amount)
    customer_id = _get_or_create_customer(uid, req.auth.token.get("email"))

    # Pre-generate a stable ID: used as both the idempotency key and the
    # Firestore transaction doc ID, so retries never double-charge or
    # double-write.
    transaction_id = str(uuid.uuid4())

    transaction_ref = db.collection("paymentTransactions").document(transaction_id)
    transaction_ref.set({
        "buyerId": uid,
        "sellerId": seller_id,
        "sellerStripeAccountId": connected_account_id,
        "amount": amount,
        "platformFee": platform_fee,
        "sellerAmount": seller_amount,
        "currency": currency,
        "status": "pending",
        "paymentIntentId": None,
        "transferId": None,
        "description": description,
        "metadata": metadata,
        "createdAt": firestore.SERVER_TIMESTAMP,
        "updatedAt": firestore.SERVER_TIMESTAMP,
    })

    try:
        payment_intent = stripe.PaymentIntent.create(
            amount=amount,
            currency=currency,
            customer=customer_id,
            application_fee_amount=platform_fee,
            transfer_data={"destination": connected_account_id},
            description=description or "Platform transaction",
            metadata={
                "buyerId": uid,
                "sellerId": seller_id,
                "transactionId": transaction_id,
                **{k: str(v) for k, v in metadata.items()},
            },
            idempotency_key=transaction_id,
        )
    except stripe.error.StripeError as e:
        transaction_ref.update({"status": "failed", "updatedAt": firestore.SERVER_TIMESTAMP})
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.INTERNAL, str(e))

    transaction_ref.update({
        "paymentIntentId": payment_intent.id,
        "updatedAt": firestore.SERVER_TIMESTAMP,
    })

    return {
        "success": True,
        "clientSecret": payment_intent.client_secret,
        "paymentIntentId": payment_intent.id,
        "transactionId": transaction_id,
        "amount": amount,
        "platformFee": platform_fee,
        "sellerAmount": seller_amount,
    }


# ============================================================================
# DEAL PAYMENTS (escrow: separate charges and transfers)
# ============================================================================
# 1. The buyer pays the platform (amount + fee, MXN) through a PaymentIntent.
# 2. Once it succeeds the server writes the deal status "Depositado"
#    (paymentTransferred=True) and notifies the seller to ship to Paklan.
#    Paklan verifies the products and manually sets transactions/{id}.status
#    to "Liberar"; release_deal_on_liberar then transfers the seller's amount
#    (Paklan keeps the commission) and the server writes "Completado".
# 3. When the buyer releases the payment (status "Completado", paymentDone=True)
#    the seller's part is transferred to their connected account.
# 4. If the deal is cancelled after being paid, the buyer is fully refunded.

DEAL_CURRENCY = "mxn"
_PI_REUSABLE_STATUSES = ("requires_payment_method", "requires_confirmation", "requires_action")


def _to_cents(value) -> int:
    return int(round(float(value or 0) * 100))


def _deal_amounts(deal: dict) -> tuple[int, int, int]:
    """Returns (total charged to buyer, platform fee, seller amount) in cents."""
    seller_amount = _to_cents(deal.get("amount"))
    platform_fee = _to_cents(deal.get("fee"))
    return seller_amount + platform_fee, platform_fee, seller_amount


def _append_deal_status(deal_id: str, overrides: dict) -> None:
    """Appends a status doc (same shape the app writes) and points the deal to it."""
    deal_ref = db.collection("transactions").document(deal_id)
    deal = deal_ref.get().to_dict() or {}
    previous_id = deal.get("statusId")
    previous = {}
    if previous_id:
        previous = deal_ref.collection("status").document(previous_id).get().to_dict() or {}

    new_ref = deal_ref.collection("status").document()
    payload = {
        key: previous.get(key)
        for key in (
            "buyerConfirmation", "sellerConfirmation", "sellerId", "buyerId",
            "cancelled", "reimbursementDone", "paymentDone", "paymentTransferred",
        )
    }
    payload.update({
        "transactionId": deal_id,
        "statusId": new_ref.id,
        "previousStateId": previous_id,
        **overrides,
    })
    new_ref.set(payload)
    deal_ref.update({"status": overrides["status"], "statusId": new_ref.id})


def _stripe_field(obj, name):
    """Reads a field from either a plain dict (webhook payload) or a StripeObject."""
    if isinstance(obj, dict):
        return obj.get(name)
    return getattr(obj, name, None)


def _mark_deal_paid(payment_ref, payment_intent) -> None:
    """Idempotent: records the payment and moves the deal to 'Depositado' (Trato Pagado)."""
    snap = payment_ref.get()
    data = snap.to_dict() or {}
    if data.get("status") != "succeeded":
        payment_ref.update({
            "status": "succeeded",
            "chargeId": _stripe_field(payment_intent, "latest_charge"),
            "updatedAt": firestore.SERVER_TIMESTAMP,
        })

    deal_id = data.get("dealId")
    if not deal_id:
        return
    deal_ref = db.collection("transactions").document(deal_id)
    deal = deal_ref.get().to_dict() or {}
    status_id = deal.get("statusId")
    current = deal_ref.collection("status").document(status_id).get().to_dict() if status_id else {}
    if (current or {}).get("paymentTransferred"):
        return
    _append_deal_status(deal_id, {
        "status": "Depositado",
        "details": "Pago recibido y resguardado por Paklan. El vendedor debe enviar los productos a la bodega de Paklan para su verificación.",
        "paymentTransferred": True,
        "paymentDone": False,
        "cancelled": False,
    })


def _find_deal_payment(deal_id: str, status: str):
    matches = (
        db.collection("paymentTransactions")
        .where("dealId", "==", deal_id)
        .where("status", "==", status)
        .limit(1)
        .stream()
    )
    for doc in matches:
        return doc.reference, doc.to_dict() or {}
    return None, None


def _release_deal_payment(deal_id: str) -> None:
    payment_ref, data = _find_deal_payment(deal_id, "succeeded")
    if payment_ref is None or data.get("transferId"):
        return
    deal = db.collection("transactions").document(deal_id).get().to_dict() or {}
    if deal.get("status") != "Liberar":
        return

    seller_id = data.get("sellerId")
    user_snap = db.collection("users").document(seller_id).get()
    account_id = (user_snap.to_dict() or {}).get("stripeConnectedAccountId") if user_snap.exists else None

    ready = False
    if account_id:
        try:
            ready = bool(stripe.Account.retrieve(account_id).payouts_enabled)
        except stripe.error.StripeError as e:
            print(f"Could not retrieve account {account_id}: {e}")

    if not ready:
        if data.get("payoutStatus") != "awaiting_seller_onboarding":
            payment_ref.update({
                "payoutStatus": "awaiting_seller_onboarding",
                "updatedAt": firestore.SERVER_TIMESTAMP,
            })
            _create_notification(
                user_id=seller_id,
                notif_type="payout_pending",
                title="Configura tu cuenta de cobro",
                body="Paklan verificó tus productos y el pago está listo para liberarse. Completa tu cuenta de Stripe para recibirlo.",
                target_type="transaction",
                target_id=deal_id,
            )
        return

    transfer_args = {
        "amount": data.get("sellerAmount", 0),
        "currency": data.get("currency", DEAL_CURRENCY),
        "destination": account_id,
        "transfer_group": f"deal_{deal_id}",
        "metadata": {"dealId": deal_id, "paymentId": payment_ref.id},
        "idempotency_key": f"transfer_{payment_ref.id}",
    }
    if data.get("chargeId"):
        transfer_args["source_transaction"] = data["chargeId"]
    try:
        transfer = stripe.Transfer.create(**transfer_args)
    except stripe.error.StripeError as e:
        payment_ref.update({
            "payoutStatus": "transfer_failed",
            "payoutError": str(e),
            "updatedAt": firestore.SERVER_TIMESTAMP,
        })
        return

    payment_ref.update({
        "transferId": transfer.id,
        "payoutStatus": "transferred",
        "updatedAt": firestore.SERVER_TIMESTAMP,
    })
    _append_deal_status(deal_id, {
        "status": "Completado",
        "details": "Productos verificados por Paklan. El pago fue transferido al vendedor.",
        "paymentTransferred": True,
        "paymentDone": True,
        "cancelled": False,
    })


def _release_pending_payouts(seller_id: str) -> None:
    pending = (
        db.collection("paymentTransactions")
        .where("sellerId", "==", seller_id)
        .where("payoutStatus", "==", "awaiting_seller_onboarding")
        .stream()
    )
    for doc in pending:
        deal_id = (doc.to_dict() or {}).get("dealId")
        if deal_id:
            _release_deal_payment(deal_id)


def _refund_deal_payment(deal_id: str) -> None:
    payment_ref, data = _find_deal_payment(deal_id, "succeeded")
    if payment_ref is None or data.get("transferId") or data.get("refundId"):
        return
    try:
        refund = stripe.Refund.create(
            payment_intent=data.get("paymentIntentId"),
            metadata={"dealId": deal_id, "paymentId": payment_ref.id},
            idempotency_key=f"refund_{payment_ref.id}",
        )
    except stripe.error.StripeError as e:
        payment_ref.update({"refundError": str(e), "updatedAt": firestore.SERVER_TIMESTAMP})
        return
    payment_ref.update({
        "status": "refunded",
        "refundId": refund.id,
        "updatedAt": firestore.SERVER_TIMESTAMP,
    })
    _create_notification(
        user_id=data.get("buyerId"),
        notif_type="payment_refunded",
        title="Pago reembolsado",
        body="El trato fue cancelado y tu pago será reembolsado.",
        target_type="transaction",
        target_id=deal_id,
    )


@https_fn.on_call(
    max_instances=40,
    memory=256,
    timeout_sec=30,
    region=REGION,
    secrets=[STRIPE_SECRET_KEY],
)
def create_deal_payment_intent(req: https_fn.CallableRequest) -> dict:
    uid = _require_auth(req)
    stripe.api_key = STRIPE_SECRET_KEY.value

    deal_id = req.data.get("transactionId")
    if not deal_id:
        raise https_fn.HttpsError(
            https_fn.FunctionsErrorCode.INVALID_ARGUMENT, "transactionId is required."
        )

    deal_ref = db.collection("transactions").document(deal_id)
    deal_snap = deal_ref.get()
    if not deal_snap.exists:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.NOT_FOUND, "Deal not found.")
    deal = deal_snap.to_dict() or {}
    members = deal.get("members") or {}
    if members.get("buyerId") != uid:
        raise https_fn.HttpsError(
            https_fn.FunctionsErrorCode.PERMISSION_DENIED, "Only the buyer can pay this deal."
        )

    status_id = deal.get("statusId")
    status = deal_ref.collection("status").document(status_id).get().to_dict() if status_id else {}
    status = status or {}
    if status.get("cancelled") or not (status.get("buyerConfirmation") and status.get("sellerConfirmation")):
        raise https_fn.HttpsError(
            https_fn.FunctionsErrorCode.FAILED_PRECONDITION,
            "El trato aún no está confirmado por ambas partes.",
        )
    if status.get("paymentTransferred"):
        raise https_fn.HttpsError(
            https_fn.FunctionsErrorCode.FAILED_PRECONDITION, "Este trato ya fue pagado."
        )

    total, platform_fee, seller_amount = _deal_amounts(deal)
    if total <= 0 or seller_amount <= 0:
        raise https_fn.HttpsError(
            https_fn.FunctionsErrorCode.FAILED_PRECONDITION, "Invalid deal amount."
        )

    def _payload(payment_id, payment_intent):
        return {
            "success": True,
            "clientSecret": payment_intent.client_secret,
            "paymentIntentId": payment_intent.id,
            "paymentId": payment_id,
            "amount": total,
            "platformFee": platform_fee,
            "sellerAmount": seller_amount,
            "currency": DEAL_CURRENCY,
        }

    try:
        stale = (
            db.collection("paymentTransactions")
            .where("dealId", "==", deal_id)
            .where("status", "==", "pending")
            .stream()
        )
        for doc in stale:
            info = doc.to_dict() or {}
            if not info.get("paymentIntentId"):
                doc.reference.update({"status": "canceled", "updatedAt": firestore.SERVER_TIMESTAMP})
                continue
            existing_pi = stripe.PaymentIntent.retrieve(info["paymentIntentId"])
            if existing_pi.status == "succeeded":
                _mark_deal_paid(doc.reference, existing_pi)
                return {"success": True, "alreadyPaid": True}
            if existing_pi.status in _PI_REUSABLE_STATUSES and existing_pi.amount == total:
                return _payload(doc.id, existing_pi)
            if existing_pi.status in _PI_REUSABLE_STATUSES or existing_pi.status == "processing":
                stripe.PaymentIntent.cancel(existing_pi.id)
            doc.reference.update({"status": "canceled", "updatedAt": firestore.SERVER_TIMESTAMP})

        customer_id = _get_or_create_customer(uid, req.auth.token.get("email"))
        payment_id = str(uuid.uuid4())
        payment_ref = db.collection("paymentTransactions").document(payment_id)
        payment_ref.set({
            "dealId": deal_id,
            "buyerId": uid,
            "sellerId": members.get("sellerId"),
            "amount": total,
            "platformFee": platform_fee,
            "sellerAmount": seller_amount,
            "currency": DEAL_CURRENCY,
            "status": "pending",
            "paymentIntentId": None,
            "chargeId": None,
            "transferId": None,
            "payoutStatus": "held",
            "description": deal.get("name"),
            "createdAt": firestore.SERVER_TIMESTAMP,
            "updatedAt": firestore.SERVER_TIMESTAMP,
        })

        payment_intent = stripe.PaymentIntent.create(
            amount=total,
            currency=DEAL_CURRENCY,
            customer=customer_id,
            automatic_payment_methods={"enabled": True},
            transfer_group=f"deal_{deal_id}",
            description=f"Paklan: {deal.get('name') or deal_id}",
            metadata={
                "transactionId": payment_id,
                "dealId": deal_id,
                "buyerId": uid,
                "sellerId": members.get("sellerId") or "",
            },
            idempotency_key=payment_id,
        )
    except stripe.error.StripeError as e:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.INTERNAL, str(e))

    payment_ref.update({
        "paymentIntentId": payment_intent.id,
        "updatedAt": firestore.SERVER_TIMESTAMP,
    })
    return _payload(payment_id, payment_intent)


@https_fn.on_call(
    max_instances=40,
    memory=256,
    timeout_sec=30,
    region=REGION,
    secrets=[STRIPE_SECRET_KEY],
)
def confirm_deal_payment(req: https_fn.CallableRequest) -> dict:
    """Verifies the PaymentIntent with Stripe after the PaymentSheet closes."""
    uid = _require_auth(req)
    stripe.api_key = STRIPE_SECRET_KEY.value

    deal_id = req.data.get("transactionId")
    if not deal_id:
        raise https_fn.HttpsError(
            https_fn.FunctionsErrorCode.INVALID_ARGUMENT, "transactionId is required."
        )

    payments = (
        db.collection("paymentTransactions")
        .where("dealId", "==", deal_id)
        .where("buyerId", "==", uid)
        .stream()
    )
    last_status = None
    for doc in payments:
        info = doc.to_dict() or {}
        if info.get("status") not in ("pending", "succeeded") or not info.get("paymentIntentId"):
            continue
        try:
            payment_intent = stripe.PaymentIntent.retrieve(info["paymentIntentId"])
        except stripe.error.StripeError as e:
            raise https_fn.HttpsError(https_fn.FunctionsErrorCode.INTERNAL, str(e))
        last_status = payment_intent.status
        if payment_intent.status == "succeeded":
            _mark_deal_paid(doc.reference, payment_intent)
            return {"paid": True, "status": "succeeded"}
    return {"paid": False, "status": last_status}


@firestore_fn.on_document_created(
    max_instances=40,
    memory=256,
    document="transactions/{transactionId}/status/{statusId}",
    region=REGION,
    secrets=[STRIPE_SECRET_KEY],
)
def settle_deal_payment(event: firestore_fn.Event[firestore_fn.DocumentSnapshot | None]) -> None:
    """Refunds the buyer when a paid deal is cancelled before the funds are released."""
    if event.data is None:
        return
    stripe.api_key = STRIPE_SECRET_KEY.value
    status = event.data.to_dict() or {}
    deal_id = event.params["transactionId"]

    if status.get("cancelled") and not status.get("paymentDone"):
        _refund_deal_payment(deal_id)


@firestore_fn.on_document_updated(
    max_instances=40,
    memory=256,
    document="transactions/{transactionId}",
    region=REGION,
    secrets=[STRIPE_SECRET_KEY],
)
def release_deal_on_liberar(
    event: firestore_fn.Event[firestore_fn.Change[firestore_fn.DocumentSnapshot]]
) -> None:
    """Paklan marks a deal 'Liberar' after verifying the products; transfers the funds to the seller."""
    before = event.data.before.to_dict() or {}
    after = event.data.after.to_dict() or {}
    if before.get("status") == "Liberar" or after.get("status") != "Liberar":
        return
    stripe.api_key = STRIPE_SECRET_KEY.value
    _release_deal_payment(event.params["transactionId"])


# ============================================================================
# PAYMENT METHODS
# ============================================================================

@https_fn.on_call(
    max_instances=40,
    memory=256,
    region=REGION,
    secrets=[STRIPE_SECRET_KEY],
)
def attach_payment_method(req: https_fn.CallableRequest) -> dict:
    uid = _require_auth(req)
    stripe.api_key = STRIPE_SECRET_KEY.value

    payment_method_id = req.data.get("paymentMethodId")
    if not payment_method_id:
        raise https_fn.HttpsError(
            https_fn.FunctionsErrorCode.INVALID_ARGUMENT, "paymentMethodId is required."
        )

    customer_id = _get_or_create_customer(uid, req.auth.token.get("email"))

    try:
        stripe.PaymentMethod.attach(payment_method_id, customer=customer_id)

        existing = stripe.PaymentMethod.list(customer=customer_id, type="card")
        is_first = len(existing.data) == 1

        if is_first:
            stripe.Customer.modify(
                customer_id,
                invoice_settings={"default_payment_method": payment_method_id},
            )

        payment_method = stripe.PaymentMethod.retrieve(payment_method_id)
    except stripe.error.StripeError as e:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.INTERNAL, str(e))

    card = payment_method.card
    db.collection("paymentMethods").document(payment_method_id).set({
        "userId": uid,
        "stripePaymentMethodId": payment_method_id,
        "type": payment_method.type,
        "card": {
            "brand": card.brand,
            "last4": card.last4,
            "expMonth": card.exp_month,
            "expYear": card.exp_year,
        } if card else None,
        "isDefault": is_first,
        "createdAt": firestore.SERVER_TIMESTAMP,
    })

    return {"success": True, "paymentMethodId": payment_method_id, "isDefault": is_first}


@https_fn.on_call(
    max_instances=40,
    memory=256,
    region=REGION,
    secrets=[STRIPE_SECRET_KEY],
)
def get_payment_methods(req: https_fn.CallableRequest) -> dict:
    uid = _require_auth(req)
    stripe.api_key = STRIPE_SECRET_KEY.value

    user_snap = db.collection("users").document(uid).get()
    customer_id = (user_snap.to_dict() or {}).get("stripeCustomerId") if user_snap.exists else None

    if not customer_id:
        return {"paymentMethods": []}

    try:
        payment_methods = stripe.PaymentMethod.list(customer=customer_id, type="card")
        customer = stripe.Customer.retrieve(customer_id)
    except stripe.error.StripeError as e:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.INTERNAL, str(e))

    default_id = customer.invoice_settings.default_payment_method

    methods = [{
        "id": pm.id,
        "type": pm.type,
        "card": {
            "brand": pm.card.brand,
            "last4": pm.card.last4,
            "expMonth": pm.card.exp_month,
            "expYear": pm.card.exp_year,
        } if pm.card else None,
        "isDefault": pm.id == default_id,
    } for pm in payment_methods.data]

    return {"paymentMethods": methods}


# ============================================================================
# WEBHOOK — RECEIVE ONLY
# ============================================================================
# The HTTP endpoint's only job is to verify the signature and persist the
# raw event. All business logic runs in `process_stripe_webhook_event`
# below (a Firestore trigger), which decouples Stripe's webhook timeout
# from our processing time and gives us automatic retry-on-write-failure
# plus a durable audit log for free.

@https_fn.on_request(
    max_instances=40,
    memory=256,
    region=REGION,
    secrets=[STRIPE_WEBHOOK_SECRET, STRIPE_CONNECT_WEBHOOK_SECRET],
)
def stripe_webhook(req: https_fn.Request) -> https_fn.Response:
    if req.method != "POST":
        return https_fn.Response("Method not allowed", status=405)

    signature = req.headers.get("stripe-signature", "")
    payload = req.get_data()

    # Platform events and Connect events are signed with different secrets.
    event = None
    for name, param in (
        ("STRIPE_WEBHOOK_SECRET", STRIPE_WEBHOOK_SECRET),
        ("STRIPE_CONNECT_WEBHOOK_SECRET", STRIPE_CONNECT_WEBHOOK_SECRET),
    ):
        secret = (param.value or "").strip()
        if not secret:
            continue
        try:
            event = stripe.Webhook.construct_event(payload, signature, secret)
            break
        except (ValueError, stripe.SignatureVerificationError) as e:
            print(f"stripe_webhook: {name} (...{secret[-4:]}) failed: {e}")

    if event is None:
        print(f"stripe_webhook: invalid signature, header present={bool(signature)}, body bytes={len(payload)}")
        return https_fn.Response("Invalid signature", status=400)

    raw_event = json.loads(payload)

    # Event ID as doc ID + create() makes this idempotent against Stripe's retries.
    try:
        db.collection("webhookEvents").document(raw_event["id"]).create({
            "type": raw_event["type"],
            "stripeEventId": raw_event["id"],
            "account": raw_event.get("account"),
            "processed": False,
            "data": raw_event["data"],
            "createdAt": firestore.SERVER_TIMESTAMP,
        })
    except AlreadyExists:
        pass

    return https_fn.Response("ok", status=200)


@firestore_fn.on_document_created(
    max_instances=40,
    document="webhookEvents/{eventId}",
    region=REGION,
    secrets=[STRIPE_SECRET_KEY],
)
def process_stripe_webhook_event(event: firestore_fn.Event[firestore_fn.DocumentSnapshot]) -> None:
    snapshot = event.data
    if snapshot is None:
        return

    payload = snapshot.to_dict()
    event_type = payload.get("type")
    data_object = (payload.get("data") or {}).get("object", {})

    handlers = {
        "payment_intent.succeeded": _handle_payment_intent_succeeded,
        "payment_intent.payment_failed": _handle_payment_intent_failed,
        "account.updated": _handle_account_updated,
        "transfer.created": _handle_transfer_created,
        "charge.refunded": _handle_charge_refunded,
    }

    handler = handlers.get(event_type)
    if handler:
        handler(data_object)

    snapshot.reference.update({
        "processed": True,
        "processedAt": firestore.SERVER_TIMESTAMP,
    })


def _handle_payment_intent_succeeded(payment_intent: dict) -> None:
    transaction_id = (payment_intent.get("metadata") or {}).get("transactionId")
    if not transaction_id:
        return
    payment_ref = db.collection("paymentTransactions").document(transaction_id)
    if not payment_ref.get().exists:
        return
    _mark_deal_paid(payment_ref, payment_intent)


def _handle_payment_intent_failed(payment_intent: dict) -> None:
    transaction_id = (payment_intent.get("metadata") or {}).get("transactionId")
    if not transaction_id:
        return
    db.collection("paymentTransactions").document(transaction_id).update({
        "status": "failed",
        "updatedAt": firestore.SERVER_TIMESTAMP,
    })


def _handle_account_updated(account: dict) -> None:
    account_id = account.get("id")
    if not account_id:
        return
    account_ref = db.collection("connectedAccounts").document(account_id)
    if not account_ref.get().exists:
        return
    account_ref.update({
        "chargesEnabled": account.get("charges_enabled", False),
        "payoutsEnabled": account.get("payouts_enabled", False),
        "onboardingComplete": account.get("details_submitted", False),
        "updatedAt": firestore.SERVER_TIMESTAMP,
    })
    owner_id = (account_ref.get().to_dict() or {}).get("userId")
    if owner_id and account.get("payouts_enabled"):
        stripe.api_key = STRIPE_SECRET_KEY.value
        _release_pending_payouts(owner_id)


def _handle_transfer_created(transfer: dict) -> None:
    source_payment_intent = transfer.get("source_transaction")
    if not source_payment_intent:
        return
    matches = (
        db.collection("paymentTransactions")
        .where("paymentIntentId", "==", source_payment_intent)
        .limit(1)
        .stream()
    )
    for doc in matches:
        doc.reference.update({
            "transferId": transfer.get("id"),
            "updatedAt": firestore.SERVER_TIMESTAMP,
        })


def _handle_charge_refunded(charge: dict) -> None:
    payment_intent_id = charge.get("payment_intent")
    if not payment_intent_id:
        return
    matches = (
        db.collection("paymentTransactions")
        .where("paymentIntentId", "==", payment_intent_id)
        .limit(1)
        .stream()
    )
    for doc in matches:
        doc.reference.update({
            "status": "refunded",
            "updatedAt": firestore.SERVER_TIMESTAMP,
        })


# ============================================================================
# SELLER STATS AGGREGATION
# ============================================================================
# Keeps a running per-seller balance sheet in `sellerStats/{sellerId}` so the
# app never has to run an aggregation query over the full transactions
# collection to render an earnings dashboard.

@firestore_fn.on_document_updated(
    max_instances=40,
    document="paymentTransactions/{transactionId}",
    region=REGION,
)
def update_seller_stats_on_transaction_change(
    event: firestore_fn.Event[firestore_fn.Change[firestore_fn.DocumentSnapshot]]
) -> None:
    before = event.data.before.to_dict() or {}
    after = event.data.after.to_dict() or {}

    if before.get("status") == after.get("status"):
        return  # Only react to a status transition.
    if after.get("status") != "succeeded":
        return

    seller_id = after.get("sellerId")
    if not seller_id:
        return

    db.collection("sellerStats").document(seller_id).set({
        "totalEarningsCents": firestore.Increment(after.get("sellerAmount", 0)),
        "totalPlatformFeesCents": firestore.Increment(after.get("platformFee", 0)),
        "totalTransactions": firestore.Increment(1),
        "updatedAt": firestore.SERVER_TIMESTAMP,
    }, merge=True)


@firestore_fn.on_document_updated(
    max_instances=40,
    document="paymentTransactions/{transactionId}",
    region=REGION,
)
def notify_seller_on_payment_succeeded(
    event: firestore_fn.Event[firestore_fn.Change[firestore_fn.DocumentSnapshot]]
) -> None:
    before = event.data.before.to_dict() or {}
    after = event.data.after.to_dict() or {}
    if before.get("status") == after.get("status") or after.get("status") != "succeeded":
        return

    seller_id = after.get("sellerId")
    if not seller_id:
        return

    _create_notification(
        user_id=seller_id,
        notif_type="new_payment",
        title="Pago recibido",
        body="Para liberar el pago, envía los productos, una vez enviados a Paklan y verificados, se liberarán los recursos",
        target_type="transaction",
        target_id=after.get("dealId") or event.params["transactionId"],
        extra={"amountCents": after.get("sellerAmount", 0)},
    )
    _create_notification(
        user_id=after.get("buyerId"),
        notif_type="payment_succeeded",
        title="Pago exitoso",
        body="Tu pago está resguardado por Paklan y se liberará al vendedor cuando se verifiquen los productos.",
        target_type="transaction",
        target_id=after.get("dealId") or event.params["transactionId"],
    )


# ---------------------------------------------------------------------------
# Notification center
# notifications/{id}: userId, type, title, body, deepLink, targetType,
# targetId, data, read, createdAt. deepLink format: paklan://<targetType>/<id>
# ---------------------------------------------------------------------------

def _create_notification(user_id, notif_type, title, body, target_type, target_id, extra=None) -> None:
    if not user_id:
        return
    firestore.client().collection("notifications").add({
        "userId": user_id,
        "type": notif_type,
        "title": title,
        "body": body,
        "targetType": target_type,
        "targetId": target_id,
        "deepLink": f"paklan://{target_type}/{target_id}",
        "data": extra or {},
        "read": False,
        "createdAt": firestore.SERVER_TIMESTAMP,
    })


def _resolve_chat_origin(chat_data: dict) -> tuple[str, str]:
    """Find which collection the chat's transactionId belongs to."""
    origin_id = chat_data.get("transactionId") or ""
    origin_type = chat_data.get("originType")
    if origin_type and origin_id:
        return origin_type, origin_id
    db = firestore.client()
    for collection, kind in (
        ("SellPosts", "sell"),
        ("ISOPosts", "iso"),
        ("ExchangePosts", "exchange"),
        ("transactions", "transaction"),
    ):
        if origin_id and db.collection(collection).document(origin_id).get().exists:
            return kind, origin_id
    return "chat", chat_data.get("chatId", "")


def _adjust_notification_counter(user_id: str, delta: int) -> None:
    if not user_id:
        return
    db = firestore.client()
    user_ref = db.collection("users").document(user_id)

    @firestore.transactional
    def _apply(txn):
        snap = user_ref.get(transaction=txn)
        if not snap.exists:
            return
        current = snap.get("notificationNumber") or 0
        txn.update(user_ref, {"notificationNumber": max(0, current + delta)})

    _apply(db.transaction())


@firestore_fn.on_document_created(
    max_instances=40,
    document="notifications/{notificationId}",
    region=REGION,
)
def on_notification_doc_created(event: firestore_fn.Event[firestore_fn.DocumentSnapshot | None]) -> None:
    if event.data is None:
        return
    data = event.data.to_dict() or {}
    if not data.get("read", False):
        _adjust_notification_counter(data.get("userId"), 1)


@firestore_fn.on_document_updated(
    max_instances=40,
    document="notifications/{notificationId}",
    region=REGION,
)
def on_notification_doc_updated(event: firestore_fn.Event[firestore_fn.Change[firestore_fn.DocumentSnapshot | None]]) -> None:
    if event.data is None or event.data.before is None or event.data.after is None:
        return
    before = event.data.before.to_dict() or {}
    after = event.data.after.to_dict() or {}
    if not before.get("read", False) and after.get("read", False):
        _adjust_notification_counter(after.get("userId"), -1)


@firestore_fn.on_document_deleted(
    max_instances=40,
    document="notifications/{notificationId}",
    region=REGION,
)
def on_notification_doc_deleted(event: firestore_fn.Event[firestore_fn.DocumentSnapshot | None]) -> None:
    if event.data is None:
        return
    data = event.data.to_dict() or {}
    if not data.get("read", False):
        _adjust_notification_counter(data.get("userId"), -1)


@firestore_fn.on_document_created(
    max_instances=40,
    document="transactions/{transactionId}",
    region=REGION,
)
def notify_on_deal_created(event: firestore_fn.Event[firestore_fn.DocumentSnapshot | None]) -> None:
    if event.data is None:
        return
    deal = event.data.to_dict() or {}
    members = deal.get("members", {})
    seller_id = members.get("sellerId")
    buyer_id = members.get("buyerId")
    created_by = deal.get("createdBy")
    if created_by == buyer_id:
        recipient, sender = seller_id, members.get("buyerDisplayName", "Alguien")
    elif created_by == seller_id:
        recipient, sender = buyer_id, members.get("sellerDisplayName", "Alguien")
    else:
        return
    _create_notification(
        user_id=recipient,
        notif_type="new_deal",
        title="Nuevo trato",
        body=f"{sender} te envió un trato por \"{deal.get('name', '')}\".",
        target_type="transaction",
        target_id=event.params["transactionId"],
    )


@firestore_fn.on_document_created(
    max_instances=40,
    document="TransactionTrade/{tradeId}",
    region=REGION,
)
def notify_on_trade_created(event: firestore_fn.Event[firestore_fn.DocumentSnapshot | None]) -> None:
    if event.data is None:
        return
    trade = event.data.to_dict() or {}
    _create_notification(
        user_id=trade.get("traderAId"),
        notif_type="new_trade",
        title="Nueva oferta de trueque",
        body=f"{trade.get('traderBDisplayName', 'Alguien')} te ofreció un trueque por \"{trade.get('productOffered', '')}\".",
        target_type="trade",
        target_id=event.params["tradeId"],
    )



# ============================================================================
# ADMIN PANEL
# Roles: the owner is the single account whose uid is the SUPER_ADMIN_UID
# param (full control, manages admins). Up to MAX_ADMINS accounts listed in
# admins/{uid} can release deals and block users. Everything goes through
# these callables, so permissions are enforced server-side.
# ============================================================================

MAX_ADMINS = 3


def _admin_role(uid: str):
    if not uid:
        return None
    if uid == SUPER_ADMIN_UID.value:
        return "owner"
    return "admin" if db.collection("admins").document(uid).get().exists else None


def _require_admin(req: https_fn.CallableRequest, owner_only: bool = False) -> tuple[str, str]:
    uid = _require_auth(req)
    role = _admin_role(uid)
    if role is None or (owner_only and role != "owner"):
        raise https_fn.HttpsError(
            https_fn.FunctionsErrorCode.PERMISSION_DENIED, "No tienes permisos de administrador."
        )
    return uid, role


def _iso(value):
    return value.isoformat() if hasattr(value, "isoformat") else None


def _user_summary(uid: str, data: dict) -> dict:
    return {
        "uid": uid,
        "displayName": data.get("displayName") or f"{data.get('firstName', '')} {data.get('lastName', '')}".strip(),
        "email": data.get("email"),
        "blocked": bool(data.get("blocked")),
        "blockedReason": data.get("blockedReason"),
        "role": _admin_role(uid),
    }


def _audit(admin_uid: str, action: str, target: str, comment: str = "") -> None:
    db.collection("adminAuditLog").add({
        "adminId": admin_uid,
        "action": action,
        "target": target,
        "comment": comment,
        "createdAt": firestore.SERVER_TIMESTAMP,
    })


@https_fn.on_call(max_instances=20, memory=256, region=REGION)
def admin_get_role(req: https_fn.CallableRequest) -> dict:
    uid = _require_auth(req)
    return {"role": _admin_role(uid) or "none"}


@https_fn.on_call(max_instances=20, memory=256, region=REGION)
def admin_list_pending_releases(req: https_fn.CallableRequest) -> dict:
    _require_admin(req)
    deals = db.collection("transactions").where("status", "in", ["Depositado", "Liberar"]).get()
    names: dict = {}

    def _name(user_id):
        if user_id and user_id not in names:
            snap = db.collection("users").document(user_id).get()
            names[user_id] = (snap.to_dict() or {}).get("displayName") if snap.exists else None
        return names.get(user_id)

    items = []
    for doc in deals:
        deal = doc.to_dict() or {}
        members = deal.get("members") or {}
        _, payment = _find_deal_payment(doc.id, "succeeded")
        items.append({
            "transactionId": doc.id,
            "name": deal.get("name"),
            "dealDetails": deal.get("dealDetails"),
            "amount": deal.get("amount"),
            "fee": deal.get("fee"),
            "status": deal.get("status"),
            "buyerId": members.get("buyerId"),
            "sellerId": members.get("sellerId"),
            "buyerName": _name(members.get("buyerId")),
            "sellerName": _name(members.get("sellerId")),
            "updatedDate": _iso(deal.get("updatedDate")),
            "payoutStatus": (payment or {}).get("payoutStatus"),
            "releaseComment": deal.get("releaseComment"),
        })
    items.sort(key=lambda item: item.get("updatedDate") or "")
    return {"items": items}


@https_fn.on_call(max_instances=20, memory=256, region=REGION)
def admin_release_deal(req: https_fn.CallableRequest) -> dict:
    """Marks a verified deal as 'Liberar'; release_deal_on_liberar transfers the funds."""
    admin_uid, _ = _require_admin(req)
    deal_id = req.data.get("transactionId")
    comment = (req.data.get("comment") or "").strip()
    if not deal_id:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.INVALID_ARGUMENT, "transactionId is required.")
    if len(comment) < 3:
        raise https_fn.HttpsError(
            https_fn.FunctionsErrorCode.INVALID_ARGUMENT, "Agrega un comentario de la verificación."
        )

    deal_ref = db.collection("transactions").document(deal_id)
    deal = deal_ref.get().to_dict() or {}
    if not deal:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.NOT_FOUND, "Deal not found.")
    status_id = deal.get("statusId")
    current = deal_ref.collection("status").document(status_id).get().to_dict() if status_id else {}
    current = current or {}
    if (
        deal.get("status") != "Depositado"
        or not current.get("paymentTransferred")
        or current.get("paymentDone")
        or current.get("cancelled")
    ):
        raise https_fn.HttpsError(
            https_fn.FunctionsErrorCode.FAILED_PRECONDITION,
            "El trato no está pendiente de liberación.",
        )
    payment_ref, _ = _find_deal_payment(deal_id, "succeeded")
    if payment_ref is None:
        raise https_fn.HttpsError(
            https_fn.FunctionsErrorCode.FAILED_PRECONDITION, "No hay un pago confirmado para este trato."
        )

    deal_ref.update({
        "releaseComment": comment,
        "releasedBy": admin_uid,
        "releasedAt": firestore.SERVER_TIMESTAMP,
    })
    _append_deal_status(deal_id, {
        "status": "Liberar",
        "details": "Productos verificados por Paklan. Liberando el pago al vendedor.",
        "adminComment": comment,
        "releasedBy": admin_uid,
    })
    _audit(admin_uid, "release_deal", deal_id, comment)
    return {"success": True}


@https_fn.on_call(max_instances=20, memory=256, region=REGION)
def admin_search_users(req: https_fn.CallableRequest) -> dict:
    _require_admin(req)
    query = (req.data.get("query") or "").strip().lower()
    if len(query) < 3:
        raise https_fn.HttpsError(
            https_fn.FunctionsErrorCode.INVALID_ARGUMENT, "Escribe al menos 3 caracteres del correo."
        )
    results = {}
    raw_query = (req.data.get("query") or "").strip()
    for term in {query, raw_query}:
        by_email = (
            db.collection("users")
            .where(filter=firestore.FieldFilter("email", ">=", term))
            .where(filter=firestore.FieldFilter("email", "<=", term + "\uf8ff"))
            .limit(20)
            .get()
        )
        for doc in by_email:
            results[doc.id] = _user_summary(doc.id, doc.to_dict() or {})
    if "@" not in query and "/" not in raw_query and len(raw_query) >= 20:
        by_id = db.collection("users").document(raw_query).get()
        if by_id.exists:
            results[by_id.id] = _user_summary(by_id.id, by_id.to_dict() or {})
    return {"items": list(results.values())}


@https_fn.on_call(max_instances=20, memory=256, region=REGION)
def admin_list_blocked_users(req: https_fn.CallableRequest) -> dict:
    _require_admin(req)
    docs = db.collection("users").where(filter=firestore.FieldFilter("blocked", "==", True)).limit(100).get()
    return {"items": [_user_summary(doc.id, doc.to_dict() or {}) for doc in docs]}


@https_fn.on_call(max_instances=20, memory=256, region=REGION)
def admin_set_user_blocked(req: https_fn.CallableRequest) -> dict:
    admin_uid, _ = _require_admin(req)
    target = req.data.get("uid")
    blocked = bool(req.data.get("blocked"))
    reason = (req.data.get("reason") or "").strip()
    if not target:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.INVALID_ARGUMENT, "uid is required.")
    if _admin_role(target) is not None:
        raise https_fn.HttpsError(
            https_fn.FunctionsErrorCode.FAILED_PRECONDITION, "No puedes bloquear a un administrador."
        )
    user_ref = db.collection("users").document(target)
    if not user_ref.get().exists:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.NOT_FOUND, "Usuario no encontrado.")

    try:
        admin_auth.update_user(target, disabled=blocked)
        if blocked:
            admin_auth.revoke_refresh_tokens(target)
    except admin_auth.UserNotFoundError:
        pass
    user_ref.set({
        "blocked": blocked,
        "blockedReason": reason if blocked else firestore.DELETE_FIELD,
        "blockedBy": admin_uid if blocked else firestore.DELETE_FIELD,
        "blockedAt": firestore.SERVER_TIMESTAMP if blocked else firestore.DELETE_FIELD,
    }, merge=True)
    _audit(admin_uid, "block_user" if blocked else "unblock_user", target, reason)
    return {"success": True}


@https_fn.on_call(max_instances=20, memory=256, region=REGION)
def admin_list_admins(req: https_fn.CallableRequest) -> dict:
    _require_admin(req, owner_only=True)
    items = []
    for doc in db.collection("admins").get():
        user = db.collection("users").document(doc.id).get()
        items.append(_user_summary(doc.id, user.to_dict() or {}))
    return {"items": items, "max": MAX_ADMINS}


@https_fn.on_call(max_instances=20, memory=256, region=REGION)
def admin_add_admin(req: https_fn.CallableRequest) -> dict:
    owner_uid, _ = _require_admin(req, owner_only=True)
    target = req.data.get("uid")
    if not target:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.INVALID_ARGUMENT, "uid is required.")
    user = db.collection("users").document(target).get()
    if not user.exists:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.NOT_FOUND, "Usuario no encontrado.")
    if (user.to_dict() or {}).get("blocked"):
        raise https_fn.HttpsError(
            https_fn.FunctionsErrorCode.FAILED_PRECONDITION, "No puedes agregar a un usuario bloqueado."
        )
    if _admin_role(target) is not None:
        raise https_fn.HttpsError(
            https_fn.FunctionsErrorCode.ALREADY_EXISTS, "El usuario ya es administrador."
        )
    if len(db.collection("admins").get()) >= MAX_ADMINS:
        raise https_fn.HttpsError(
            https_fn.FunctionsErrorCode.FAILED_PRECONDITION,
            f"Solo puedes tener {MAX_ADMINS} administradores adicionales.",
        )
    db.collection("admins").document(target).set({
        "addedBy": owner_uid,
        "addedAt": firestore.SERVER_TIMESTAMP,
    })
    _audit(owner_uid, "add_admin", target)
    return {"success": True}


@https_fn.on_call(max_instances=20, memory=256, region=REGION)
def admin_remove_admin(req: https_fn.CallableRequest) -> dict:
    owner_uid, _ = _require_admin(req, owner_only=True)
    target = req.data.get("uid")
    if not target:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.INVALID_ARGUMENT, "uid is required.")
    db.collection("admins").document(target).delete()
    _audit(owner_uid, "remove_admin", target)
    return {"success": True}
